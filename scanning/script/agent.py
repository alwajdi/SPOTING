import argparse
import json
import logging
import os
import socket
import time
import uuid
from datetime import datetime, timezone
from logging.handlers import RotatingFileHandler
from pathlib import Path

from common.api_client import APIClient
from machine_id import get_machine_id

DEFAULT_CONFIG_PATH = "config.json"
DEFAULT_POLL_INTERVAL_SECONDS = 10
DEFAULT_UPLOAD_RETRY_SECONDS = 30

LOGGER = logging.getLogger("spoting-agent")


def parse_args():
    parser = argparse.ArgumentParser(description="SPOTING scanning agent")
    parser.add_argument(
        "--config",
        default=os.getenv("SPOTING_AGENT_CONFIG", DEFAULT_CONFIG_PATH),
        help="Path to the SPOTING agent config.json file",
    )
    return parser.parse_args()


def load_config(config_path):
    path = Path(config_path).expanduser().resolve()

    with path.open("r", encoding="utf-8-sig") as file:
        config = json.load(file)

    config["_config_path"] = str(path)
    config.setdefault("poll_interval_seconds", DEFAULT_POLL_INTERVAL_SECONDS)
    config.setdefault("upload_retry_seconds", DEFAULT_UPLOAD_RETRY_SECONDS)
    config.setdefault("log_level", "INFO")
    config.setdefault("queue_dir", str(path.parent / "queue"))
    config.setdefault("log_dir", str(path.parent / "logs"))
    config.setdefault("log_file", "spoting-agent.log")

    return config


def setup_logging(config):
    level_name = str(config.get("log_level", "INFO")).upper()
    level = getattr(logging, level_name, logging.INFO)
    log_dir = Path(config["log_dir"]).expanduser().resolve()
    log_dir.mkdir(parents=True, exist_ok=True)
    log_path = log_dir / config.get("log_file", "spoting-agent.log")
    formatter = logging.Formatter("%(asctime)s %(levelname)s %(name)s: %(message)s")

    file_handler = RotatingFileHandler(
        log_path,
        maxBytes=int(config.get("log_max_bytes", 5 * 1024 * 1024)),
        backupCount=int(config.get("log_backup_count", 5)),
        encoding="utf-8",
    )
    file_handler.setFormatter(formatter)

    console_handler = logging.StreamHandler()
    console_handler.setFormatter(formatter)

    root_logger = logging.getLogger()
    root_logger.handlers = []
    root_logger.setLevel(level)
    root_logger.addHandler(file_handler)
    root_logger.addHandler(console_handler)

    LOGGER.info("Logging to %s", log_path)


def utc_now():
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def ensure_queue_dir(queue_dir):
    path = Path(queue_dir).expanduser().resolve()
    path.mkdir(parents=True, exist_ok=True)
    return path


def queue_upload(queue_dir, payload, error):
    queue_path = ensure_queue_dir(queue_dir)
    item_id = f"{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}-{uuid.uuid4().hex}.json"
    item_path = queue_path / item_id
    tmp_path = item_path.with_suffix(".tmp")

    queue_item = {
        "created_at": utc_now(),
        "attempt_count": 0,
        "last_error": str(error),
        "payload": payload,
    }

    with tmp_path.open("w", encoding="utf-8") as file:
        json.dump(queue_item, file, indent=2)

    tmp_path.replace(item_path)
    LOGGER.warning("Queued upload for retry: %s", item_path)


def submit_payload(client, payload):
    return client.submit_scan_result(
        profil_tugasan_id=payload["profil_tugasan_id"],
        agent_id=payload["ejen_id"],
        machine_id=payload["machine_id"],
        hasil=payload["hasil"],
    )


def flush_queue(client, queue_dir):
    queue_path = ensure_queue_dir(queue_dir)
    queued_files = sorted(queue_path.glob("*.json"))

    if not queued_files:
        return

    LOGGER.info("Retrying %s queued upload(s)", len(queued_files))

    for item_path in queued_files:
        item = None
        try:
            with item_path.open("r", encoding="utf-8") as file:
                item = json.load(file)

            submit_payload(client, item["payload"])
            item_path.unlink()
            LOGGER.info("Uploaded queued result: %s", item_path.name)

        except Exception as exc:
            LOGGER.warning("Queued upload still failing: %s", item_path.name)
            if item is None:
                LOGGER.exception("Queue file is unreadable: %s", item_path)
                break

            try:
                item["attempt_count"] = int(item.get("attempt_count", 0)) + 1
                item["last_error"] = str(exc)
                item["last_attempt_at"] = utc_now()

                tmp_path = item_path.with_suffix(".tmp")
                with tmp_path.open("w", encoding="utf-8") as file:
                    json.dump(item, file, indent=2)
                tmp_path.replace(item_path)
            except Exception:
                LOGGER.exception("Failed to update queue metadata: %s", item_path)
            break


def get_local_ip():
    """
    Returns the local IP address of this machine.
    Falls back to 127.0.0.1 if detection fails.
    """
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except Exception:
        return "127.0.0.1"


def main():
    args = parse_args()
    config = load_config(args.config)
    setup_logging(config)
    from common.scanner_dispatcher import execute_task

    base_url = config["backend_url"]
    tapak_id = config["tapak_id"]
    queue_dir = config["queue_dir"]
    poll_interval = int(config["poll_interval_seconds"])
    upload_retry_seconds = int(config["upload_retry_seconds"])

    LOGGER.info("Starting SPOTING agent")
    LOGGER.info("Using config: %s", config["_config_path"])

    client = APIClient(base_url)

    # -----------------------------
    # Register agent
    # -----------------------------
    while True:
        try:
            LOGGER.info("Registering agent...")

            agent = client.register_agent(
                ip_address=get_local_ip(),
                tapak_id=tapak_id
            )

            agent_id = agent["id"]

            LOGGER.info("Registered Agent ID: %s", agent_id)

            machine_id = get_machine_id()

            LOGGER.info("Machine ID: %s", machine_id)
            break

        except Exception:
            LOGGER.exception("Failed to register agent. Retrying in %s seconds.", upload_retry_seconds)
            time.sleep(upload_retry_seconds)

    # -----------------------------
    # Main polling loop
    # -----------------------------
    while True:

        try:
            flush_queue(client, queue_dir)

            LOGGER.info("Polling for pending tasks...")

            tasks = client.get_tasks(agent_id)

            LOGGER.info("Tasks received: %s", len(tasks))

            if not tasks:
                LOGGER.info("No pending tasks.")
                time.sleep(poll_interval)
                continue

            for task in tasks:

                try:

                    LOGGER.info("Running task: %s", task["kod"])

                    LOGGER.info("Executing scanner...")
                    result = execute_task(task)

                    LOGGER.info("Scanner completed. Uploading results...")

                    payload = {
                        "profil_tugasan_id": task["profil_tugasan_id"],
                        "ejen_id": agent_id,
                        "machine_id": machine_id,
                        "hasil": result,
                    }

                    try:
                        submit_payload(client, payload)
                        LOGGER.info("Upload complete.")
                    except Exception as upload_error:
                        queue_upload(queue_dir, payload, upload_error)

                except Exception:
                    LOGGER.exception("Task failed.")

            LOGGER.info("Waiting for next polling cycle...")
            time.sleep(poll_interval)

        except Exception:
            LOGGER.exception("Polling loop failed. Retrying in %s seconds.", upload_retry_seconds)
            time.sleep(upload_retry_seconds)


if __name__ == "__main__":
    main()
