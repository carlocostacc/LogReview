"""Run with python filter_comments.py in the folder containing the Gerrit CSVs."""
import csv
import re
from pathlib import Path

PROJECTS = ("neutron", "nova", "cinder")

# Broad matches are intentional. Read each candidate before counting it.
PATTERN = re.compile(
    r"\b(?:log|logger|logging)\.\w+|"
    r"\b(?:log(?:s|ged|ging|gers?)?|log[ _-]?(?:level|message)s?|"
    r"debug|info|warn(?:ing)?|critical|traceback|stack[ -]?trace)\b",
    re.IGNORECASE,
)


def filter_project(project):
    source = Path(f"{project}_comments.csv")
    destination = Path(f"{project}_filtered.csv")
    total = matched = 0
    with source.open(encoding="utf-8-sig", newline="") as infile:
        reader = csv.DictReader(infile)
        if not reader.fieldnames or "Message" not in reader.fieldnames:
            raise ValueError(f"{source} needs a Message column")
        with destination.open("w", encoding="utf-8-sig", newline="") as outfile:
            writer = csv.DictWriter(outfile, fieldnames=reader.fieldnames + ["MatchedKeywords"])
            writer.writeheader()
            for row in reader:
                total += 1
                hits = {word.lower() for word in PATTERN.findall(row["Message"] or "")}
                if hits:
                    row["MatchedKeywords"] = ", ".join(sorted(hits))
                    writer.writerow(row)
                    matched += 1
                if matched == 33:
                    break
    print(f"{destination}: {matched} candidates from {total} comments")
    return matched


if __name__ == "__main__":
    missing = [f"{p}_comments.csv" for p in PROJECTS if not Path(f"{p}_comments.csv").is_file()]
    if missing:
        raise SystemExit("Missing input files: " + ", ".join(missing))
    count = sum(filter_project(project) for project in PROJECTS)
    print(f"Total candidates: {count}")
