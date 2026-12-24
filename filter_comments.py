import argparse
import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "DataBase"
PROJECTS = ("neutron", "nova", "cinder")

# Broad matches are intentional. Read each candidate before counting it.
PATTERN = re.compile(
    r"\b(?:log|logger|logging)\.\w+|"
    r"\b(?:log(?:s|ged|ging|gers?)?|log[ _-]?(?:level|message)s?|"
    r"debug|info|warn(?:ing)?|critical|traceback|stack[ -]?trace)\b",
    re.IGNORECASE,
)


def filter_project(project):
    source = DATA / (f"{project}_comments.csv")
    destination = DATA / (f"{project}_filtered.csv")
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
    print(f"{destination}: {matched} candidates from {total} comments")
    return matched


def move_existing():
    files = [ROOT / f"{project}_{kind}.csv" for project in PROJECTS
             for kind in ("changes", "comments", "filtered")]
    files = [path for path in files if path.is_file()]
    conflicts = [path.name for path in files if (DATA / path.name).exists()]
    if conflicts:
        raise SystemExit("Nothing moved. Already in DataBase: " + ", ".join(conflicts))
    for path in files:
        path.rename(DATA / path.name)
    print(f"Moved {len(files)} CSVs to {DATA}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--move-only", action="store_true",
                        help="Move existing project CSVs into DataBase without filtering.")
    args = parser.parse_args()
    DATA.mkdir(exist_ok=True)
    if args.move_only:
        move_existing()
        raise SystemExit(0)
    missing = [f"{p}_comments.csv" for p in PROJECTS if not (DATA / f"{p}_comments.csv").is_file()]
    if missing:
        raise SystemExit("Missing input files in DataBase: " + ", ".join(missing))
    count = sum(filter_project(project) for project in PROJECTS)
    print(f"Total candidates: {count}")
