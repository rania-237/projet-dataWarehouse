from pathlib import Path
import csv
import argparse

EXPECTED_ROWS = 7540
EXPECTED_COLUMNS = 54

def prepare(source: Path, output: Path) -> None:
    with source.open("r", encoding="utf-8-sig", newline="") as f:
        reader = csv.reader(f, delimiter=";")
        rows = list(reader)

    if not rows:
        raise ValueError("Le fichier source est vide.")

    header = rows[0]
    data = rows[1:]
    if len(header) != EXPECTED_COLUMNS:
        raise ValueError(f"Nombre de colonnes inattendu : {len(header)} au lieu de {EXPECTED_COLUMNS}.")
    if len(data) != EXPECTED_ROWS:
        raise ValueError(f"Nombre de lignes inattendu : {len(data)} au lieu de {EXPECTED_ROWS}.")

    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f, delimiter=";", lineterminator="\n")
        writer.writerow(header)
        writer.writerows(data)

    print(f"Fichier préparé : {output}")
    print(f"{len(data)} lignes de données, {len(header)} colonnes.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Préparer une copie vérifiée du dataset ventes_source.csv.")
    parser.add_argument("--source", default="ventes_source.csv", type=Path)
    parser.add_argument("--output", default="ventes_source_genere.csv", type=Path)
    args = parser.parse_args()
    prepare(args.source, args.output)
