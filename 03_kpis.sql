/* =====================================================================
   Script 3 : KPIs et indicateurs pour le tableau de bord
   ===================================================================== */
USE DW_VenteProduits;
GO

/* ---- K1. Vue d'ensemble : CA, marge, panier moyen, remises ---- */
SELECT
    SUM(f.Montant)                                              AS CA_Brut,
    SUM(f.MontantFinal)                                         AS CA_Net,
    SUM(f.MontantFinal - f.CoutAchat)                           AS Marge_Brute,
    ROUND(100.0 * SUM(f.MontantFinal - f.CoutAchat) / NULLIF(SUM(f.MontantFinal), 0), 2) AS Taux_Marge_Pct,
    ROUND(100.0 * SUM(f.Reduction) / NULLIF(SUM(f.Montant), 0), 2)                       AS Taux_Remise_Pct,
    COUNT(DISTINCT f.IDPaiement)                                AS Nb_Tickets,
    SUM(f.Quantite)                                             AS Quantite_Vendue,
    ROUND(SUM(f.MontantFinal) / COUNT(DISTINCT f.IDPaiement), 2)                          AS Panier_Moyen,
    ROUND(1.0 * SUM(f.Quantite) / COUNT(DISTINCT f.IDPaiement), 2)                        AS Articles_Par_Ticket
FROM dw.FaitVenteProduits f;

/* ---- K2. Evolution mensuelle du CA et variation vs mois precedent ---- */
WITH m AS (
    SELECT c.Mois, SUM(f.MontantFinal) AS CA_Net, SUM(f.MontantFinal - f.CoutAchat) AS Marge
    FROM dw.FaitVenteProduits f JOIN dw.DimCalendrier c ON c.ClefDate = f.ClefDatePaiement
    GROUP BY c.Mois
)
SELECT Mois, CA_Net, Marge,
       ROUND(100.0 * (CA_Net - LAG(CA_Net) OVER (ORDER BY Mois)) / NULLIF(LAG(CA_Net) OVER (ORDER BY Mois), 0), 2) AS Evolution_Pct
FROM m ORDER BY Mois;

/* ---- K3. Performance par magasin / region ---- */
SELECT m.Region, m.NomMagasin,
       SUM(f.MontantFinal)                                     AS CA_Net,
       SUM(f.MontantFinal - f.CoutAchat)                       AS Marge_Brute,
       COUNT(DISTINCT f.IDPaiement)                            AS Nb_Tickets,
       ROUND(SUM(f.MontantFinal) / COUNT(DISTINCT f.IDPaiement), 2) AS Panier_Moyen,
       RANK() OVER (ORDER BY SUM(f.MontantFinal) DESC)         AS Rang_CA
FROM dw.FaitVenteProduits f JOIN dw.DimMagasin m ON m.ClefMagasin = f.ClefMagasin
GROUP BY m.Region, m.NomMagasin
ORDER BY CA_Net DESC;

/* ---- K4. Top 10 produits par CA et leur taux de marge ---- */
SELECT TOP (10) p.CodeProduit, p.DescriptionProduit, p.Rayon,
       SUM(f.Quantite)      AS Quantite,
       SUM(f.MontantFinal)  AS CA_Net,
       ROUND(100.0 * SUM(f.MontantFinal - f.CoutAchat) / NULLIF(SUM(f.MontantFinal), 0), 2) AS Taux_Marge_Pct
FROM dw.FaitVenteProduits f JOIN dw.DimProduit p ON p.ClefProduit = f.ClefProduit
GROUP BY p.CodeProduit, p.DescriptionProduit, p.Rayon
ORDER BY CA_Net DESC;

/* ---- K5. Poids de chaque rayon dans le CA (et marge) ---- */
SELECT p.Rayon,
       SUM(f.MontantFinal) AS CA_Net,
       ROUND(100.0 * SUM(f.MontantFinal) / SUM(SUM(f.MontantFinal)) OVER (), 2) AS Part_CA_Pct,
       ROUND(100.0 * SUM(f.MontantFinal - f.CoutAchat) / NULLIF(SUM(f.MontantFinal), 0), 2) AS Taux_Marge_Pct
FROM dw.FaitVenteProduits f JOIN dw.DimProduit p ON p.ClefProduit = f.ClefProduit
GROUP BY p.Rayon ORDER BY CA_Net DESC;

/* ---- K6. Frequentation par jour de semaine et par heure ---- */
SELECT c.Jour, c.Ferie, t.Heure, COUNT(DISTINCT f.IDPaiement) AS Nb_Tickets, SUM(f.MontantFinal) AS CA_Net
FROM dw.FaitVenteProduits f
JOIN dw.DimCalendrier c ON c.ClefDate = f.ClefDatePaiement
JOIN dw.DimTemps t      ON t.ClefTemps = f.ClefHeurePaiement
GROUP BY c.Jour, c.Ferie, t.Heure
ORDER BY CASE c.Jour WHEN N'Lundi' THEN 1 WHEN N'Mardi' THEN 2 WHEN N'Mercredi' THEN 3
                     WHEN N'Jeudi' THEN 4 WHEN N'Vendredi' THEN 5 WHEN N'Samedi' THEN 6 ELSE 7 END,
         c.Ferie, t.Heure;

/* ---- K7. Efficacite des promotions ---- */
SELECT pr.NomPromotion, pr.TypePromotion,
       SUM(f.Quantite)       AS Quantite,
       SUM(f.Montant)        AS CA_Brut,
       SUM(f.Reduction)      AS Remises_Accordees,
       SUM(f.MontantFinal)   AS CA_Net,
       ROUND(100.0 * SUM(f.MontantFinal - f.CoutAchat) / NULLIF(SUM(f.MontantFinal), 0), 2) AS Taux_Marge_Pct
FROM dw.FaitVenteProduits f JOIN dw.DimPromotion pr ON pr.ClefPromotion = f.ClefPromotion
GROUP BY pr.NomPromotion, pr.TypePromotion
ORDER BY CA_Net DESC;

/* ---- K8. Part des ventes sous promotion ---- */
SELECT ROUND(100.0 * SUM(CASE WHEN f.ClefPromotion <> -1 THEN f.MontantFinal ELSE 0 END)
             / SUM(f.MontantFinal), 2) AS Part_CA_Sous_Promo_Pct
FROM dw.FaitVenteProduits f;

/* ---- K9. Clients fideles vs anonymes ---- */
SELECT CASE WHEN f.ClefClient = -1 THEN N'Anonyme' ELSE N'Carte fidelite' END AS Segment,
       COUNT(DISTINCT f.IDPaiement)  AS Nb_Tickets,
       SUM(f.MontantFinal)           AS CA_Net,
       ROUND(SUM(f.MontantFinal) / COUNT(DISTINCT f.IDPaiement), 2) AS Panier_Moyen
FROM dw.FaitVenteProduits f
GROUP BY CASE WHEN f.ClefClient = -1 THEN N'Anonyme' ELSE N'Carte fidelite' END;

/* ---- K10. CA par tranche d'age et sexe (clients fideles) ---- */
SELECT CASE WHEN c.Age IS NULL THEN N'Inconnu' WHEN c.Age < 25 THEN N'< 25 ans' WHEN c.Age < 35 THEN N'25-34' WHEN c.Age < 50 THEN N'35-49'
            WHEN c.Age < 65 THEN N'50-64' ELSE N'65+' END AS Tranche_Age,
       c.SexeClient,
       COUNT(DISTINCT c.NumeroCarteClient) AS Nb_Clients,
       SUM(f.MontantFinal)                 AS CA_Net
FROM dw.FaitVenteProduits f JOIN dw.DimClient c ON c.ClefClient = f.ClefClient
WHERE f.ClefClient <> -1
GROUP BY CASE WHEN c.Age IS NULL THEN N'Inconnu' WHEN c.Age < 25 THEN N'< 25 ans' WHEN c.Age < 35 THEN N'25-34' WHEN c.Age < 50 THEN N'35-49'
              WHEN c.Age < 65 THEN N'50-64' ELSE N'65+' END, c.SexeClient
ORDER BY Tranche_Age, c.SexeClient;

/* ---- K11. Taux de fidelisation : clients ayant achete sur >= 2 mois distincts ---- */
WITH x AS (
    SELECT c.NumeroCarteClient, COUNT(DISTINCT cal.Mois) AS Nb_Mois
    FROM dw.FaitVenteProduits f
    JOIN dw.DimClient c       ON c.ClefClient = f.ClefClient
    JOIN dw.DimCalendrier cal ON cal.ClefDate = f.ClefDatePaiement
    WHERE f.ClefClient <> -1
    GROUP BY c.NumeroCarteClient
)
SELECT COUNT(*) AS Clients_Actifs,
       SUM(CASE WHEN Nb_Mois >= 2 THEN 1 ELSE 0 END) AS Clients_Recurrents,
       ROUND(100.0 * SUM(CASE WHEN Nb_Mois >= 2 THEN 1 ELSE 0 END) / COUNT(*), 2) AS Taux_Recurrence_Pct
FROM x;

/* ---- K12. Modes de paiement et types de caisse ---- */
SELECT mp.Description AS Mode_Paiement, ca.TypeCaisse,
       COUNT(DISTINCT f.IDPaiement) AS Nb_Tickets, SUM(f.MontantFinal) AS CA_Net,
       ROUND(100.0 * COUNT(DISTINCT f.IDPaiement) / SUM(COUNT(DISTINCT f.IDPaiement)) OVER (), 2) AS Part_Tickets_Pct
FROM dw.FaitVenteProduits f
JOIN dw.DimModePaiement mp ON mp.ClefModePaiement = f.ClefModePaiement
JOIN dw.DimCaisse ca       ON ca.ClefCaisse = f.ClefCaisse
GROUP BY mp.Description, ca.TypeCaisse
ORDER BY CA_Net DESC;

/* ---- K13. Demonstration SCD2 : historique des versions d'une dimension ---- */
SELECT ClefMagasin, NumeroMagasin, NomMagasin, Directeur, Zone, ZonePrecedente,
       Region, RegionPrecedente, DateDebut, DateFin, EstCourant
FROM dw.DimMagasin ORDER BY NumeroMagasin, DateDebut;
/* ---- K14. Heures pleines / creuses et Jour / Nuit ---- */
SELECT t.HeureCreuse, t.JourNuit,
       COUNT(DISTINCT f.IDPaiement) AS Nb_Tickets, SUM(f.MontantFinal) AS CA_Net
FROM dw.FaitVenteProduits f JOIN dw.DimTemps t ON t.ClefTemps = f.ClefHeurePaiement
GROUP BY t.HeureCreuse, t.JourNuit;

/* ---- K15. CA cumule depuis le debut de l'annee (YTD) ---- */
SELECT c.Annee, c.Mois, SUM(f.MontantFinal) AS CA_Net,
       SUM(SUM(f.MontantFinal)) OVER (PARTITION BY c.Annee ORDER BY c.Mois) AS CA_Cumul_YTD
FROM dw.FaitVenteProduits f JOIN dw.DimCalendrier c ON c.ClefDate = f.ClefDatePaiement
GROUP BY c.Annee, c.Mois ORDER BY c.Mois;

/* ---- K16. CA par zone, et CA depuis la derniere renovation ---- */
SELECT m.Zone, m.NomMagasin, SUM(f.MontantFinal) AS CA_Net,
       SUM(CASE WHEN c.[Date] >= m.DateDerniereRenovation THEN f.MontantFinal ELSE 0 END) AS CA_Depuis_Renovation
FROM dw.FaitVenteProduits f
JOIN dw.DimMagasin m    ON m.ClefMagasin = f.ClefMagasin
JOIN dw.DimCalendrier c ON c.ClefDate = f.ClefDatePaiement
GROUP BY m.Zone, m.NomMagasin ORDER BY m.Zone, CA_Net DESC;

/* ---- K17. Marge par categorie, ventes par marque et par emplacement ---- */
SELECT p.CategorieProduit, SUM(f.MontantFinal) AS CA_Net,
       ROUND(100.0 * SUM(f.MontantFinal - f.CoutAchat) / NULLIF(SUM(f.MontantFinal), 0), 2) AS Taux_Marge_Pct
FROM dw.FaitVenteProduits f JOIN dw.DimProduit p ON p.ClefProduit = f.ClefProduit
GROUP BY p.CategorieProduit ORDER BY CA_Net DESC;

SELECT p.MarqueProduit, SUM(f.Quantite) AS Quantite, SUM(f.MontantFinal) AS CA_Net
FROM dw.FaitVenteProduits f JOIN dw.DimProduit p ON p.ClefProduit = f.ClefProduit
GROUP BY p.MarqueProduit ORDER BY CA_Net DESC;

SELECT p.Rayon, p.Rangee, p.Etagere, SUM(f.MontantFinal) AS CA_Net
FROM dw.FaitVenteProduits f JOIN dw.DimProduit p ON p.ClefProduit = f.ClefProduit
GROUP BY p.Rayon, p.Rangee, p.Etagere ORDER BY p.Rayon, CA_Net DESC;

/* ---- K18. Profil client : statut marital, enfants, revenu du foyer ---- */
SELECT c.StatutMarital, c.NombreEnfants,
       COUNT(DISTINCT c.NumeroCarteClient) AS Nb_Clients, SUM(f.MontantFinal) AS CA_Net
FROM dw.FaitVenteProduits f JOIN dw.DimClient c ON c.ClefClient = f.ClefClient
WHERE f.ClefClient <> -1
GROUP BY c.StatutMarital, c.NombreEnfants ORDER BY c.StatutMarital, c.NombreEnfants;

SELECT c.RevenusFoyer,
       COUNT(DISTINCT c.NumeroCarteClient) AS Nb_Clients, SUM(f.MontantFinal) AS CA_Net
FROM dw.FaitVenteProduits f JOIN dw.DimClient c ON c.ClefClient = f.ClefClient
WHERE f.ClefClient <> -1
GROUP BY c.RevenusFoyer ORDER BY c.RevenusFoyer;
GO
