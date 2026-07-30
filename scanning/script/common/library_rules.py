import json
import logging
import sys
from pathlib import Path


LOGGER = logging.getLogger("spoting-agent.library-rules")


def _script_dir():
    if getattr(sys, "frozen", False) and hasattr(sys, "_MEIPASS"):
        return Path(sys._MEIPASS)

    return Path(__file__).resolve().parents[1]


def load_api_rules(library_name):
    filename = f"{library_name}_api_rules.json"
    script_dir = _script_dir()

    candidates = [
        script_dir / "databases" / filename,
        script_dir / "tools" / library_name / filename,
    ]

    LOGGER.debug(
        "Looking for %s API rules in: %s",
        library_name,
        ", ".join(str(path) for path in candidates),
    )

    for path in candidates:
        if path.exists():
            LOGGER.debug("Loading %s API rules from %s", library_name, path)
            with path.open("r", encoding="utf-8") as file:
                return json.load(file)

    LOGGER.warning(
        "No %s API rules file found. Crypto API detection coverage for %s will be empty.",
        library_name,
        library_name,
    )
    return {}
