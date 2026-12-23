"""Prints how far a killed migration got. Usage: state.py <files.tar> <label>"""
import pathlib
import sqlite3
import sys
import tarfile
import tempfile

with tempfile.TemporaryDirectory() as folder:
    try:
        with tarfile.open(sys.argv[1]) as tar:
            tar.extractall(folder, filter="data")
    except tarfile.ReadError:
        sys.exit()
    file = pathlib.Path(folder, "files", "selenya.sqlite")
    if not file.exists():
        print(f"  kill {sys.argv[2]}: no database yet")
        sys.exit()
    leftovers = [p.name for p in file.parent.glob("selenya.sqlite-*")]
    db = sqlite3.connect(file)
    try:
        rows = db.execute("select count(*) from encrypted_records").fetchone()[0]
        outcome = db.execute("select outcome from milestones").fetchone()
        print(f"  kill {sys.argv[2]}: {rows} records, outcome {outcome and outcome[0]}, {leftovers}")
    except sqlite3.OperationalError as error:
        print(f"  kill {sys.argv[2]}: {error}")
    db.close()
