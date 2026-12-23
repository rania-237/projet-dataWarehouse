# Data Warehouse : ventes de produits en grande distribution

Entrepôt de données SQL Server modélisé en étoile, avec son ETL en T-SQL et ses requêtes d’indicateurs.

Auteure : Rania Chorbene

## Modèle

- **Table de faits** : `FaitVenteProduits` (une ligne = un produit sur un ticket de caisse).
- **8 dimensions** : Calendrier, Temps, Caisse, Magasin, Promotion, Produit, Client, Mode de paiement.
- **Historisation** : SCD type 2 (Caisse, Magasin, Produit, Client), SCD type 1 (Mode de paiement), SCD type 3 (zone et région du magasin).

## Contenu

| Fichier | Rôle |
|---|---|
| `01_create_dw.sql` | Crée la base `DW_VenteProduits`, les tables, les contraintes et les index |
| `02_etl.sql` | Charge le CSV, nettoie les données, alimente les dimensions et les faits, contrôle la qualité |
| `03_kpis.sql` | Indicateurs : chiffre d’affaires, marge, panier moyen, promotions, clients, etc. |
| `ventes_source.csv` | Données sources (séparateur `;`, UTF-8) |
| `generate_ventes_source.py` | Vérifie le CSV (lignes et colonnes) et en écrit une copie |
| `Rapport_DataWarehouse.pdf` | Rapport du projet |
| `captures_SSMS/` | Captures d’écran de l’exécution dans SSMS |

## Exécution

Prérequis : SQL Server et SQL Server Management Studio (SSMS).

1. Copier `ventes_source.csv` dans `C:\DW\` sur la machine du serveur SQL, ou modifier la variable `@fichier` dans `02_etl.sql`.
2. Exécuter `01_create_dw.sql`. **Attention : ce script supprime et recrée les tables si elles existent.**
3. Exécuter `02_etl.sql`.
4. Exécuter `03_kpis.sql`.

À la fin de l’ETL, les montants `CA_Final_Source` et `CA_Final_DW` doivent être identiques.
