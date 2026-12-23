USE DW_VenteProduits;
GO
SET NOCOUNT ON;
SET DATEFIRST 1;                       
GO

/* ---------------------------------------------------------------------
   E1. EXTRACT : chargement du CSV dans la zone de transit
   --------------------------------------------------------------------- */
TRUNCATE TABLE stg.VenteBrute;

DECLARE @fichier NVARCHAR(400) = N'C:\DW\ventes_source.csv';   
DECLARE @cmd NVARCHAR(MAX) =
    N'BULK INSERT stg.VenteBrute FROM ''' + @fichier + N'''
      WITH (FIRSTROW = 2, FIELDTERMINATOR = '';'', ROWTERMINATOR = ''0x0a'',
            CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);';
EXEC sys.sp_executesql @cmd;

SELECT COUNT(*) AS LignesStaging FROM stg.VenteBrute;
GO

/* ---------------------------------------------------------------------
   T1. TRANSFORM : typage et nettoyage dans une table temporaire
       (TRY_CONVERT : une valeur invalide devient NULL puis est rejetee)
   --------------------------------------------------------------------- */
DROP TABLE IF EXISTS #V;
SELECT
    NULLIF(LTRIM(RTRIM(IDPaiement)), '')                          AS IDPaiement,
    TRY_CONVERT(DATE,  DatePaiement, 23)                          AS DatePaiement,
    TRY_CONVERT(TIME(0), HeurePaiement)                           AS HeurePaiement,
    TRY_CONVERT(INT, NumeroCaisse)                                AS NumeroCaisse,
    NULLIF(TypeCaisse, '')                                        AS TypeCaisse,
    TRY_CONVERT(INT, NumeroMagasin)                               AS NumeroMagasin,
    NomMagasin, Rue, Ville, Departement, Pays, CodePostal, Directeur,
    Zone, NULLIF(ZonePrecedente,'') AS ZonePrecedente,
    Region, NULLIF(RegionPrecedente,'') AS RegionPrecedente,
    TRY_CONVERT(DATE, DatePremiereOuverture, 23)                  AS DatePremiereOuverture,
    TRY_CONVERT(DATE, DateDerniereRenovation, 23)                 AS DateDerniereRenovation,
    NULLIF(CodePromotion,'') AS CodePromotion, NomPromotion, TypePromotion,
    TRY_CONVERT(DATE, DateDebutPromotion, 23)                     AS DateDebutPromotion,
    TRY_CONVERT(DATE, DateFinPromotion, 23)                       AS DateFinPromotion,
    NULLIF(CodeProduit,'') AS CodeProduit, DescriptionProduit, MarqueProduit,
    SousSousCategorie, SousCategorie, Categorie, Rayon,
    TRY_CONVERT(DECIMAL(10,2), PrixRecommande)                    AS PrixRecommande,
    Rangee, Secteur, Etagere,
    NULLIF(NumeroCarteClient,'') AS NumeroCarteClient, NomClient, PrenomClient,
    CodePostalClient, VilleClient, AdresseClient,
    TRY_CONVERT(DATE, DateCarteFidelite, 23)                      AS DateCarteFidelite,
    TRY_CONVERT(DATE, DateNaissanceClient, 23)                    AS DateNaissanceClient,
    NULLIF(SexeClient,'') AS SexeClient, StatutMarital,
    TRY_CONVERT(TINYINT, TRY_CONVERT(DECIMAL(5,1), NombreEnfants)) AS NombreEnfants,
    TRY_CONVERT(DECIMAL(12,2), RevenusFoyer)                      AS RevenusFoyer,
    NULLIF(CodePaiement,'') AS CodePaiement, DescriptionPaiement, TypePaiement,
    TRY_CONVERT(INT, Quantite)                                    AS Quantite,
    TRY_CONVERT(DECIMAL(10,2), MontantUnitaire)                   AS MontantUnitaire,
    TRY_CONVERT(DECIMAL(12,2), CoutAchat)                         AS CoutAchat,
    ISNULL(TRY_CONVERT(DECIMAL(12,2), Reduction), 0)              AS Reduction
INTO #V
FROM stg.VenteBrute;


DROP TABLE IF EXISTS #Rejets;
SELECT * INTO #Rejets FROM #V
WHERE IDPaiement IS NULL OR DatePaiement IS NULL OR HeurePaiement IS NULL OR NumeroCaisse IS NULL
   OR NumeroMagasin IS NULL OR CodeProduit IS NULL OR CodePaiement IS NULL
   OR Quantite IS NULL OR Quantite <= 0 OR MontantUnitaire IS NULL OR CoutAchat IS NULL;

DELETE v FROM #V v
WHERE EXISTS (SELECT 1 FROM #Rejets r WHERE ISNULL(r.IDPaiement, '') = ISNULL(v.IDPaiement, '')
              AND ISNULL(r.CodeProduit, '') = ISNULL(v.CodeProduit, '')
              AND ISNULL(r.NumeroCaisse, -1) = ISNULL(v.NumeroCaisse, -1));
GO
DECLARE @dateJour DATE = CAST(GETDATE() AS DATE);   -- date de chargement (debut des versions SCD2)

/* ---------------------------------------------------------------------
   L1. DimCalendrier [FV] : generation 2025-2027 (1 095 jours)
   --------------------------------------------------------------------- */
;WITH N AS (
    SELECT TOP (1095) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
), D AS (
    SELECT DATEADD(DAY, i, CONVERT(DATE, '2025-01-01')) AS d FROM N
)
INSERT dw.DimCalendrier (ClefDate, [Date], Jour, Semaine, SemaineAnnee, Mois, MoisAnnee,
                         Trimestre, TrimestreAnnee, Annee, Ferie)
SELECT
    CONVERT(INT, CONVERT(CHAR(8), d, 112)),
    d,
    CHOOSE(DATEPART(WEEKDAY, d), N'Lundi', N'Mardi', N'Mercredi', N'Jeudi', N'Vendredi', N'Samedi', N'Dimanche'),
    CONCAT(YEAR(DATEADD(DAY, 26 - DATEPART(ISO_WEEK, d), d)), N'-S', RIGHT(CONCAT('0', DATEPART(ISO_WEEK, d)), 2)),
    DATEPART(ISO_WEEK, d),
    CONCAT(YEAR(d), N'-', RIGHT(CONCAT('0', MONTH(d)), 2)),
    CHOOSE(MONTH(d), N'Janvier', N'Février', N'Mars', N'Avril', N'Mai', N'Juin', N'Juillet',
                     N'Août', N'Septembre', N'Octobre', N'Novembre', N'Décembre'),
    CONCAT(YEAR(d), N'-T', DATEPART(QUARTER, d)),
    CONCAT(N'T', DATEPART(QUARTER, d)),
    YEAR(d),
    CASE WHEN (MONTH(d) = 1  AND DAY(d) = 1)  OR (MONTH(d) = 5  AND DAY(d) IN (1, 8))
           OR (MONTH(d) = 7  AND DAY(d) = 14) OR (MONTH(d) = 8  AND DAY(d) = 15)
           OR (MONTH(d) = 11 AND DAY(d) IN (1, 11)) OR (MONTH(d) = 12 AND DAY(d) = 25)
           OR d IN ('2025-04-21','2025-05-29','2025-06-09',      -- lundi de Paques, Ascension, Pentecote
                    '2026-04-06','2026-05-14','2026-05-25',
                    '2027-03-29','2027-05-06','2027-05-17')
         THEN 1 ELSE 0 END
FROM D
WHERE NOT EXISTS (SELECT 1 FROM dw.DimCalendrier c WHERE c.ClefDate = CONVERT(INT, CONVERT(CHAR(8), D.d, 112)));

/* ---------------------------------------------------------------------
   L2. DimTemps [FV] : 1 440 minutes
   --------------------------------------------------------------------- */
;WITH N AS (
    SELECT TOP (1440) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT dw.DimTemps (ClefTemps, Temps, Heure, Minute, AmPm, JourNuit, HeureCreuse)
SELECT
    (i / 60) * 100 + (i % 60),
    TIMEFROMPARTS(i / 60, i % 60, 0, 0, 0),
    i / 60, i % 60,
    CASE WHEN i / 60 < 12 THEN 'AM' ELSE 'PM' END,
    CASE WHEN i / 60 BETWEEN 7 AND 19 THEN N'Jour' ELSE N'Nuit' END,
    CASE WHEN i / 60 BETWEEN 11 AND 13 OR i / 60 BETWEEN 17 AND 19 THEN N'Pleine' ELSE N'Creuse' END
FROM N
WHERE NOT EXISTS (SELECT 1 FROM dw.DimTemps t WHERE t.ClefTemps = (N.i / 60) * 100 + (N.i % 60));

/* ---------------------------------------------------------------------
   L3. DimModePaiement [CV] : SCD type 1 (MERGE)
   --------------------------------------------------------------------- */
DROP TABLE IF EXISTS #SrcPaiement;
SELECT CodePaiement, DescriptionPaiement, TypePaiement
INTO #SrcPaiement
FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY CodePaiement ORDER BY IDPaiement DESC) AS rn FROM #V) x
WHERE rn = 1;

MERGE dw.DimModePaiement AS t
USING #SrcPaiement AS s ON t.CodePaiement = s.CodePaiement
WHEN MATCHED AND EXISTS (SELECT t.Description, t.TypePaiement EXCEPT SELECT s.DescriptionPaiement, s.TypePaiement)
    THEN UPDATE SET t.Description = s.DescriptionPaiement, t.TypePaiement = s.TypePaiement
WHEN NOT MATCHED BY TARGET
    THEN INSERT (CodePaiement, Description, TypePaiement)
         VALUES (s.CodePaiement, s.DescriptionPaiement, ISNULL(s.TypePaiement, N'Autre'));

/* ---------------------------------------------------------------------
   L4. DimPromotion [FV] : insertion seule (jamais de mise a jour)
   --------------------------------------------------------------------- */
INSERT dw.DimPromotion (CodePromotion, NomPromotion, TypePromotion, DateDebut, DateFin)
SELECT CodePromotion, NomPromotion, TypePromotion, DateDebutPromotion, DateFinPromotion
FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY CodePromotion ORDER BY IDPaiement DESC) AS rn
      FROM #V WHERE CodePromotion IS NOT NULL) x
WHERE rn = 1
  AND NOT EXISTS (SELECT 1 FROM dw.DimPromotion p WHERE p.CodePromotion = x.CodePromotion);

/* ---------------------------------------------------------------------
   L5. DimCaisse [HV] : SCD type 2 sur TypeCaisse
   --------------------------------------------------------------------- */
DROP TABLE IF EXISTS #SrcCaisse;
SELECT NumeroCaisse, TypeCaisse
INTO #SrcCaisse
FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY NumeroCaisse ORDER BY DatePaiement DESC, IDPaiement DESC) AS rn FROM #V) x
WHERE rn = 1;

-- 1) fermer la version courante si le type a change
UPDATE d SET d.DateFin = @dateJour, d.EstCourant = 0
FROM dw.DimCaisse d JOIN #SrcCaisse s ON s.NumeroCaisse = d.NumeroCaisse
WHERE d.EstCourant = 1 AND d.TypeCaisse <> ISNULL(s.TypeCaisse, d.TypeCaisse);

-- 2) creer la nouvelle version (ou la 1re version d'une nouvelle caisse)
INSERT dw.DimCaisse (NumeroCaisse, TypeCaisse, DateDebut, DateFin, EstCourant)
SELECT s.NumeroCaisse, ISNULL(s.TypeCaisse, N'Standard'),
       CASE WHEN EXISTS (SELECT 1 FROM dw.DimCaisse o WHERE o.NumeroCaisse = s.NumeroCaisse)
            THEN @dateJour ELSE CONVERT(DATE, '1900-01-01') END,
       CONVERT(DATE, '9999-12-31'), 1
FROM #SrcCaisse s
WHERE NOT EXISTS (SELECT 1 FROM dw.DimCaisse d WHERE d.NumeroCaisse = s.NumeroCaisse AND d.EstCourant = 1);

/* ---------------------------------------------------------------------
   L6. DimMagasin [HV] : SCD2 sur Directeur ; Zone/Region : [CV] + [PV]
   --------------------------------------------------------------------- */
DROP TABLE IF EXISTS #SrcMagasin;
SELECT NumeroMagasin, NomMagasin, Rue, Ville, Departement, Pays, CodePostal, Directeur,
       Zone, ZonePrecedente, Region, RegionPrecedente, DatePremiereOuverture, DateDerniereRenovation
INTO #SrcMagasin
FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY NumeroMagasin ORDER BY DatePaiement DESC, IDPaiement DESC) AS rn FROM #V) x
WHERE rn = 1;

-- 1) attributs [CV] ecrases sur toutes les versions ; [PV] : on memorise l'ancienne valeur
UPDATE d SET
    d.NomMagasin = s.NomMagasin, d.Rue = s.Rue, d.Ville = s.Ville, d.Departement = s.Departement,
    d.Pays = s.Pays, d.CodePostal = s.CodePostal,
    d.DateDerniereRenovation = s.DateDerniereRenovation,
    d.ZonePrecedente   = CASE WHEN ISNULL(d.Zone, '')   <> ISNULL(s.Zone, '')   THEN d.Zone   ELSE d.ZonePrecedente   END,
    d.Zone             = s.Zone,
    d.RegionPrecedente = CASE WHEN ISNULL(d.Region, '') <> ISNULL(s.Region, '') THEN d.Region ELSE d.RegionPrecedente END,
    d.Region           = s.Region
FROM dw.DimMagasin d JOIN #SrcMagasin s ON s.NumeroMagasin = d.NumeroMagasin;

-- 2) SCD2 : fermer la version courante si le directeur a change
UPDATE d SET d.DateFin = @dateJour, d.EstCourant = 0
FROM dw.DimMagasin d JOIN #SrcMagasin s ON s.NumeroMagasin = d.NumeroMagasin
WHERE d.EstCourant = 1 AND ISNULL(d.Directeur, '') <> ISNULL(s.Directeur, '');

-- 3) inserer les nouvelles versions
INSERT dw.DimMagasin (NomMagasin, NumeroMagasin, Rue, Ville, Departement, Pays, CodePostal, Directeur,
                      Zone, ZonePrecedente, Region, RegionPrecedente, DatePremiereOuverture,
                      DateDerniereRenovation, DateDebut, DateFin, EstCourant)
SELECT s.NomMagasin, s.NumeroMagasin, s.Rue, s.Ville, s.Departement, s.Pays, s.CodePostal, s.Directeur,
       s.Zone, ISNULL(o.ZonePrecedente, s.ZonePrecedente), s.Region, ISNULL(o.RegionPrecedente, s.RegionPrecedente),
       s.DatePremiereOuverture, s.DateDerniereRenovation,
       CASE WHEN o.ClefMagasin IS NULL THEN CONVERT(DATE, '1900-01-01') ELSE @dateJour END,
       CONVERT(DATE, '9999-12-31'), 1
FROM #SrcMagasin s
OUTER APPLY (SELECT TOP (1) m.ClefMagasin, m.ZonePrecedente, m.RegionPrecedente
             FROM dw.DimMagasin m WHERE m.NumeroMagasin = s.NumeroMagasin ORDER BY m.ClefMagasin DESC) o
WHERE NOT EXISTS (SELECT 1 FROM dw.DimMagasin d WHERE d.NumeroMagasin = s.NumeroMagasin AND d.EstCourant = 1);

/* ---------------------------------------------------------------------
   L7. DimProduit [HV] : SCD2 sur PrixProduitRecommande ; le reste [CV]
   --------------------------------------------------------------------- */
DROP TABLE IF EXISTS #SrcProduit;
SELECT CodeProduit, DescriptionProduit, MarqueProduit, SousSousCategorie, SousCategorie, Categorie,
       Rayon, PrixRecommande, Rangee, Secteur, Etagere
INTO #SrcProduit
FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY CodeProduit ORDER BY DatePaiement DESC, IDPaiement DESC) AS rn FROM #V) x
WHERE rn = 1;

UPDATE d SET
    d.DescriptionProduit = s.DescriptionProduit, d.MarqueProduit = s.MarqueProduit,
    d.SousSousCatProduit = s.SousSousCategorie, d.SousCategorieProduit = s.SousCategorie,
    d.CategorieProduit = s.Categorie, d.Rayon = s.Rayon,
    d.Rangee = s.Rangee, d.Secteur = s.Secteur, d.Etagere = s.Etagere
FROM dw.DimProduit d JOIN #SrcProduit s ON s.CodeProduit = d.CodeProduit;

UPDATE d SET d.DateFin = @dateJour, d.EstCourant = 0
FROM dw.DimProduit d JOIN #SrcProduit s ON s.CodeProduit = d.CodeProduit
WHERE d.EstCourant = 1 AND ISNULL(d.PrixProduitRecommande, -1) <> ISNULL(s.PrixRecommande, -1);

INSERT dw.DimProduit (CodeProduit, DescriptionProduit, MarqueProduit, SousSousCatProduit, SousCategorieProduit,
                      CategorieProduit, Rayon, PrixProduitRecommande, Rangee, Secteur, Etagere,
                      DateDebut, DateFin, EstCourant)
SELECT s.CodeProduit, s.DescriptionProduit, s.MarqueProduit, s.SousSousCategorie, s.SousCategorie,
       s.Categorie, s.Rayon, s.PrixRecommande, s.Rangee, s.Secteur, s.Etagere,
       CASE WHEN EXISTS (SELECT 1 FROM dw.DimProduit o WHERE o.CodeProduit = s.CodeProduit)
            THEN @dateJour ELSE CONVERT(DATE, '1900-01-01') END,
       CONVERT(DATE, '9999-12-31'), 1
FROM #SrcProduit s
WHERE NOT EXISTS (SELECT 1 FROM dw.DimProduit d WHERE d.CodeProduit = s.CodeProduit AND d.EstCourant = 1);

/* ---------------------------------------------------------------------
   L8. DimClient [HV] : SCD2 sur Age / StatutMarital / NombreEnfants / RevenusFoyer
       L'age est calcule a la date de chargement.
   --------------------------------------------------------------------- */
DROP TABLE IF EXISTS #SrcClient;
SELECT NumeroCarteClient, NomClient, PrenomClient, CodePostalClient, VilleClient, AdresseClient,
       DateCarteFidelite, DateNaissanceClient, SexeClient,
       CASE WHEN DateNaissanceClient IS NULL THEN NULL
            ELSE DATEDIFF(YEAR, DateNaissanceClient, @dateJour)
                 - CASE WHEN DATEADD(YEAR, DATEDIFF(YEAR, DateNaissanceClient, @dateJour), DateNaissanceClient) > @dateJour
                        THEN 1 ELSE 0 END END AS Age,
       StatutMarital, NombreEnfants, RevenusFoyer
INTO #SrcClient
FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY NumeroCarteClient ORDER BY DatePaiement DESC, IDPaiement DESC) AS rn
      FROM #V WHERE NumeroCarteClient IS NOT NULL) x
WHERE rn = 1;

UPDATE d SET
    d.NomClient = s.NomClient, d.PrenomClient = s.PrenomClient, d.CodePostalClient = s.CodePostalClient,
    d.VilleClient = s.VilleClient, d.AdresseClient = s.AdresseClient, d.SexeClient = s.SexeClient
FROM dw.DimClient d JOIN #SrcClient s ON s.NumeroCarteClient = d.NumeroCarteClient;

UPDATE d SET d.DateFin = @dateJour, d.EstCourant = 0
FROM dw.DimClient d JOIN #SrcClient s ON s.NumeroCarteClient = d.NumeroCarteClient
WHERE d.EstCourant = 1
  AND EXISTS (SELECT d.Age, d.StatutMarital, d.NombreEnfants, d.RevenusFoyer
              EXCEPT SELECT s.Age, s.StatutMarital, s.NombreEnfants, s.RevenusFoyer);

INSERT dw.DimClient (NomClient, PrenomClient, NumeroCarteClient, CodePostalClient, VilleClient, AdresseClient,
                     DateCarteFidelite, DateNaissanceClient, SexeClient, Age, StatutMarital, NombreEnfants,
                     RevenusFoyer, DateDebut, DateFin, EstCourant)
SELECT s.NomClient, s.PrenomClient, s.NumeroCarteClient, s.CodePostalClient, s.VilleClient, s.AdresseClient,
       s.DateCarteFidelite, s.DateNaissanceClient, s.SexeClient, s.Age, s.StatutMarital, s.NombreEnfants,
       s.RevenusFoyer,
       CASE WHEN EXISTS (SELECT 1 FROM dw.DimClient o WHERE o.NumeroCarteClient = s.NumeroCarteClient)
            THEN @dateJour ELSE CONVERT(DATE, '1900-01-01') END,
       CONVERT(DATE, '9999-12-31'), 1
FROM #SrcClient s
WHERE NOT EXISTS (SELECT 1 FROM dw.DimClient d WHERE d.NumeroCarteClient = s.NumeroCarteClient AND d.EstCourant = 1);

/* ---------------------------------------------------------------------
   L9. FaitVenteProduits : recherche des cles de substitution (lookups)
   --------------------------------------------------------------------- */
INSERT dw.FaitVenteProduits
      (ClefDatePaiement, ClefHeurePaiement, ClefCaisse, ClefMagasin, ClefPromotion, ClefProduit, ClefClient,
       ClefModePaiement, IDPaiement, Quantite, MontantUnitaire, CoutAchat, Montant, Reduction, MontantFinal)
SELECT cal.ClefDate,
       tps.ClefTemps,
       cai.ClefCaisse,
       mag.ClefMagasin,
       ISNULL(pro.ClefPromotion, -1),
       prd.ClefProduit,
       ISNULL(cli.ClefClient, -1),
       mop.ClefModePaiement,
       v.IDPaiement,
       v.Quantite,
       v.MontantUnitaire,
       v.CoutAchat,
       v.Quantite * v.MontantUnitaire,
       v.Reduction,
       v.Quantite * v.MontantUnitaire - v.Reduction
FROM #V v
JOIN dw.DimCalendrier   cal ON cal.[Date]   = v.DatePaiement
JOIN dw.DimTemps        tps ON tps.ClefTemps = DATEPART(HOUR, v.HeurePaiement) * 100 + DATEPART(MINUTE, v.HeurePaiement)
JOIN dw.DimCaisse       cai ON cai.NumeroCaisse   = v.NumeroCaisse   AND cai.EstCourant = 1
JOIN dw.DimMagasin      mag ON mag.NumeroMagasin  = v.NumeroMagasin  AND mag.EstCourant = 1
JOIN dw.DimProduit      prd ON prd.CodeProduit    = v.CodeProduit    AND prd.EstCourant = 1
JOIN dw.DimModePaiement mop ON mop.CodePaiement   = v.CodePaiement
LEFT JOIN dw.DimPromotion pro ON pro.CodePromotion = v.CodePromotion
LEFT JOIN dw.DimClient    cli ON cli.NumeroCarteClient = v.NumeroCarteClient AND cli.EstCourant = 1
-- comparaison sur la cle metier : un produit historise (SCD2) change de ClefProduit
WHERE NOT EXISTS (SELECT 1 FROM dw.FaitVenteProduits f
                  JOIN dw.DimProduit p ON p.ClefProduit = f.ClefProduit
                  WHERE f.IDPaiement = v.IDPaiement AND p.CodeProduit = v.CodeProduit);
GO

/* ---------------------------------------------------------------------
   CONTROLES QUALITE 
   --------------------------------------------------------------------- */
SELECT N'DimCalendrier'    AS [Table], COUNT(*) AS Lignes FROM dw.DimCalendrier   UNION ALL
SELECT N'DimTemps',                    COUNT(*)           FROM dw.DimTemps        UNION ALL
SELECT N'DimModePaiement',             COUNT(*)           FROM dw.DimModePaiement UNION ALL
SELECT N'DimPromotion',                COUNT(*)           FROM dw.DimPromotion    UNION ALL
SELECT N'DimCaisse',                   COUNT(*)           FROM dw.DimCaisse       UNION ALL
SELECT N'DimMagasin',                  COUNT(*)           FROM dw.DimMagasin      UNION ALL
SELECT N'DimProduit',                  COUNT(*)           FROM dw.DimProduit      UNION ALL
SELECT N'DimClient',                   COUNT(*)           FROM dw.DimClient       UNION ALL
SELECT N'FaitVenteProduits',           COUNT(*)           FROM dw.FaitVenteProduits;

-- Rapprochement source / DW : les deux montants doivent etre identiques
SELECT (SELECT SUM(TRY_CONVERT(INT, Quantite) * TRY_CONVERT(DECIMAL(10,2), MontantUnitaire)
                   - TRY_CONVERT(DECIMAL(12,2), ISNULL(NULLIF(Reduction,''), '0')))
        FROM stg.VenteBrute)                         AS CA_Final_Source,
       (SELECT SUM(MontantFinal) FROM dw.FaitVenteProduits) AS CA_Final_DW;

-- Integrite : aucune cle orpheline (doit retourner 0)
SELECT COUNT(*) AS FaitsSansMagasin
FROM dw.FaitVenteProduits f LEFT JOIN dw.DimMagasin m ON m.ClefMagasin = f.ClefMagasin
WHERE m.ClefMagasin IS NULL;
GO
