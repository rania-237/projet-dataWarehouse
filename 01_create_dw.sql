USE master;
GO
IF DB_ID(N'DW_VenteProduits') IS NULL CREATE DATABASE DW_VenteProduits;
GO
USE DW_VenteProduits;
GO
IF SCHEMA_ID(N'dw')  IS NULL EXEC(N'CREATE SCHEMA dw');
IF SCHEMA_ID(N'stg') IS NULL EXEC(N'CREATE SCHEMA stg');
GO

/* ---------- Nettoyage (ordre inverse des dependances) ---------- */
DROP TABLE IF EXISTS dw.FaitVenteProduits;
DROP TABLE IF EXISTS dw.DimCalendrier;
DROP TABLE IF EXISTS dw.DimTemps;
DROP TABLE IF EXISTS dw.DimCaisse;
DROP TABLE IF EXISTS dw.DimMagasin;
DROP TABLE IF EXISTS dw.DimPromotion;
DROP TABLE IF EXISTS dw.DimProduit;
DROP TABLE IF EXISTS dw.DimClient;
DROP TABLE IF EXISTS dw.DimModePaiement;
DROP TABLE IF EXISTS stg.VenteBrute;
GO

/* ---------- Calendrier [FV] : une ligne par jour ---------- */
CREATE TABLE dw.DimCalendrier (
    ClefDate          INT          NOT NULL,            -- SK au format AAAAMMJJ
    [Date]            DATE         NOT NULL,
    Jour              NVARCHAR(10) NOT NULL,            -- Lundi ... Dimanche
    Semaine           NVARCHAR(10) NOT NULL,            -- 2026-S03
    SemaineAnnee      TINYINT      NOT NULL,            -- 1..53 (ISO)
    Mois              NVARCHAR(7)  NOT NULL,            -- 2026-01
    MoisAnnee         NVARCHAR(10) NOT NULL,            -- Janvier ...
    Trimestre         NVARCHAR(7)  NOT NULL,            -- 2026-T1
    TrimestreAnnee    NCHAR(2)     NOT NULL,            -- T1..T4
    Annee             SMALLINT     NOT NULL,
    Ferie             BIT          NOT NULL,
    CONSTRAINT PK_DimCalendrier PRIMARY KEY CLUSTERED (ClefDate),
    CONSTRAINT UQ_DimCalendrier_Date UNIQUE ([Date])
);

/* ---------- Temps [FV] : une ligne par minute (1440 lignes) ---------- */
CREATE TABLE dw.DimTemps (
    ClefTemps    INT          NOT NULL,                 -- SK = HHMM (ex. 1435)
    Temps        TIME(0)      NOT NULL,
    Heure        TINYINT      NOT NULL,
    Minute       TINYINT      NOT NULL,
    AmPm         CHAR(2)      NOT NULL,
    JourNuit     NVARCHAR(5)  NOT NULL,                 -- Jour / Nuit
    HeureCreuse  NVARCHAR(10) NOT NULL,                 -- Creuse / Pleine
    CONSTRAINT PK_DimTemps PRIMARY KEY CLUSTERED (ClefTemps)
);

/* ---------- Mode de paiement [CV] : ecrasement (SCD type 1) ---------- */
CREATE TABLE dw.DimModePaiement (
    ClefModePaiement INT IDENTITY(1,1) NOT NULL,
    CodePaiement     NVARCHAR(10)  NOT NULL,            -- cle metier
    Description      NVARCHAR(60)  NOT NULL,            -- [CV]
    TypePaiement     NVARCHAR(30)  NOT NULL,            -- [CV]
    CONSTRAINT PK_DimModePaiement PRIMARY KEY CLUSTERED (ClefModePaiement),
    CONSTRAINT UQ_DimModePaiement_Code UNIQUE (CodePaiement)
);

/* ---------- Caisse [HV] : historisation du type de caisse (SCD type 2) ---------- */
CREATE TABLE dw.DimCaisse (
    ClefCaisse   INT IDENTITY(1,1) NOT NULL,
    NumeroCaisse INT           NOT NULL,                -- cle metier
    TypeCaisse   NVARCHAR(30)  NOT NULL,                -- [HV]
    DateDebut    DATE          NOT NULL,
    DateFin      DATE          NOT NULL,
    EstCourant   BIT           NOT NULL,
    CONSTRAINT PK_DimCaisse PRIMARY KEY CLUSTERED (ClefCaisse)
);

/* ---------- Magasin [HV] : Directeur historise, zone/region [CV]+[PV] ---------- */
CREATE TABLE dw.DimMagasin (
    ClefMagasin            INT IDENTITY(1,1) NOT NULL,
    NomMagasin             NVARCHAR(100) NOT NULL,
    NumeroMagasin          INT           NOT NULL,      -- cle metier
    Rue                    NVARCHAR(150) NULL,
    Ville                  NVARCHAR(80)  NULL,
    Departement            NVARCHAR(80)  NULL,
    Pays                   NVARCHAR(60)  NULL,
    CodePostal             NVARCHAR(10)  NULL,
    Directeur              NVARCHAR(100) NULL,          -- [HV]
    Zone                   NVARCHAR(60)  NULL,          -- [CV]
    ZonePrecedente         NVARCHAR(60)  NULL,          -- [PV]
    Region                 NVARCHAR(80)  NULL,          -- [CV]
    RegionPrecedente       NVARCHAR(80)  NULL,          -- [PV]
    DatePremiereOuverture  DATE          NULL,
    DateDerniereRenovation DATE          NULL,          -- [CV]
    DateDebut              DATE          NOT NULL,
    DateFin                DATE          NOT NULL,
    EstCourant             BIT           NOT NULL,
    CONSTRAINT PK_DimMagasin PRIMARY KEY CLUSTERED (ClefMagasin)
);

/* ---------- Promotion [FV] : jamais modifiee une fois inseree ---------- */
CREATE TABLE dw.DimPromotion (
    ClefPromotion  INT IDENTITY(1,1) NOT NULL,
    CodePromotion  NVARCHAR(20)  NOT NULL,
    NomPromotion   NVARCHAR(100) NOT NULL,
    TypePromotion  NVARCHAR(40)  NULL,
    DateDebut      DATE          NULL,
    DateFin        DATE          NULL,
    CONSTRAINT PK_DimPromotion PRIMARY KEY CLUSTERED (ClefPromotion),
    CONSTRAINT UQ_DimPromotion_Code UNIQUE (CodePromotion)
);

/* ---------- Produit [HV] : prix recommande historise, le reste [CV] ---------- */
CREATE TABLE dw.DimProduit (
    ClefProduit          INT IDENTITY(1,1) NOT NULL,
    CodeProduit          NVARCHAR(20)  NOT NULL,        -- cle metier
    DescriptionProduit   NVARCHAR(150) NULL,            -- [CV]
    MarqueProduit        NVARCHAR(80)  NULL,            -- [CV]
    SousSousCatProduit   NVARCHAR(80)  NULL,            -- [CV]
    SousCategorieProduit NVARCHAR(80)  NULL,            -- [CV]
    CategorieProduit     NVARCHAR(80)  NULL,            -- [CV]
    Rayon                NVARCHAR(80)  NULL,            -- [CV]
    PrixProduitRecommande DECIMAL(10,2) NULL,           -- [HV]
    Rangee               NVARCHAR(20)  NULL,            -- [CV]
    Secteur              NVARCHAR(20)  NULL,            -- [CV]
    Etagere              NVARCHAR(20)  NULL,            -- [CV]
    DateDebut            DATE          NOT NULL,
    DateFin              DATE          NOT NULL,
    EstCourant           BIT           NOT NULL,
    CONSTRAINT PK_DimProduit PRIMARY KEY CLUSTERED (ClefProduit)
);

/* ---------- Client [HV] : age, statut, enfants, revenus historises ---------- */
CREATE TABLE dw.DimClient (
    ClefClient            INT IDENTITY(1,1) NOT NULL,
    NomClient             NVARCHAR(80)  NULL,           -- [CV]
    PrenomClient          NVARCHAR(80)  NULL,           -- [CV]
    NumeroCarteClient     NVARCHAR(20)  NOT NULL,       -- cle metier
    CodePostalClient      NVARCHAR(10)  NULL,           -- [CV]
    VilleClient           NVARCHAR(80)  NULL,           -- [CV]
    AdresseClient         NVARCHAR(150) NULL,           -- [CV]
    DateCarteFidelite     DATE          NULL,
    DateNaissanceClient   DATE          NULL,
    SexeClient            CHAR(1)       NULL,           -- [CV]
    Age                   TINYINT       NULL,           -- [HV]
    StatutMarital         NVARCHAR(30)  NULL,           -- [HV]
    NombreEnfants         TINYINT       NULL,           -- [HV]
    RevenusFoyer          DECIMAL(12,2) NULL,           -- [HV]
    DateDebut             DATE          NOT NULL,
    DateFin               DATE          NOT NULL,
    EstCourant            BIT           NOT NULL,
    CONSTRAINT PK_DimClient PRIMARY KEY CLUSTERED (ClefClient)
);
GO

/* ---------- Membres "inconnus" (ventes sans carte / sans promotion) ---------- */
SET IDENTITY_INSERT dw.DimClient ON;
INSERT dw.DimClient (ClefClient, NomClient, PrenomClient, NumeroCarteClient, DateDebut, DateFin, EstCourant)
VALUES (-1, N'Anonyme', N'Anonyme', N'ANONYME', '1900-01-01', '9999-12-31', 1);
SET IDENTITY_INSERT dw.DimClient OFF;

SET IDENTITY_INSERT dw.DimPromotion ON;
INSERT dw.DimPromotion (ClefPromotion, CodePromotion, NomPromotion, TypePromotion)
VALUES (-1, N'AUCUNE', N'Aucune promotion', N'Aucune');
SET IDENTITY_INSERT dw.DimPromotion OFF;
GO

/* ---------- Table de faits [TF] : Vente Produits ----------
   Grain : une ligne = un produit sur un ticket de caisse.
   IDPaiement = dimension degeneree [DD] (numero de ticket). */
CREATE TABLE dw.FaitVenteProduits (
    ClefDatePaiement  INT           NOT NULL,
    ClefHeurePaiement INT           NOT NULL,
    ClefCaisse        INT           NOT NULL,
    ClefMagasin       INT           NOT NULL,
    ClefPromotion     INT           NOT NULL,
    ClefProduit       INT           NOT NULL,
    ClefClient        INT           NOT NULL,
    ClefModePaiement  INT           NOT NULL,
    IDPaiement        NVARCHAR(20)  NOT NULL,           -- [DD]
    Quantite          INT           NOT NULL,           -- [FA]
    MontantUnitaire   DECIMAL(10,2) NOT NULL,           -- [SA] non additif dans le temps
    CoutAchat         DECIMAL(12,2) NOT NULL,           -- [FA] cout total de la ligne
    Montant           DECIMAL(12,2) NOT NULL,           -- [FA] = Quantite x MontantUnitaire
    Reduction         DECIMAL(12,2) NOT NULL,           -- [FA]
    MontantFinal      DECIMAL(12,2) NOT NULL,           -- [FA] = Montant - Reduction
    CONSTRAINT PK_FaitVenteProduits PRIMARY KEY (IDPaiement, ClefProduit),
    CONSTRAINT FK_Fait_Calendrier FOREIGN KEY (ClefDatePaiement)  REFERENCES dw.DimCalendrier(ClefDate),
    CONSTRAINT FK_Fait_Temps      FOREIGN KEY (ClefHeurePaiement) REFERENCES dw.DimTemps(ClefTemps),
    CONSTRAINT FK_Fait_Caisse     FOREIGN KEY (ClefCaisse)        REFERENCES dw.DimCaisse(ClefCaisse),
    CONSTRAINT FK_Fait_Magasin    FOREIGN KEY (ClefMagasin)       REFERENCES dw.DimMagasin(ClefMagasin),
    CONSTRAINT FK_Fait_Promotion  FOREIGN KEY (ClefPromotion)     REFERENCES dw.DimPromotion(ClefPromotion),
    CONSTRAINT FK_Fait_Produit    FOREIGN KEY (ClefProduit)       REFERENCES dw.DimProduit(ClefProduit),
    CONSTRAINT FK_Fait_Client     FOREIGN KEY (ClefClient)        REFERENCES dw.DimClient(ClefClient),
    CONSTRAINT FK_Fait_ModePaie   FOREIGN KEY (ClefModePaiement)  REFERENCES dw.DimModePaiement(ClefModePaiement),
    CONSTRAINT CK_Fait_Quantite   CHECK (Quantite > 0),
    CONSTRAINT CK_Fait_Montants   CHECK (Reduction >= 0 AND MontantFinal = Montant - Reduction)
);

/* Index sur les cles etrangeres les plus filtrees */
CREATE INDEX IX_Fait_Date     ON dw.FaitVenteProduits (ClefDatePaiement) INCLUDE (Montant, Reduction, MontantFinal, CoutAchat, Quantite);
CREATE INDEX IX_Fait_Magasin  ON dw.FaitVenteProduits (ClefMagasin)      INCLUDE (MontantFinal, CoutAchat);
CREATE INDEX IX_Fait_Produit  ON dw.FaitVenteProduits (ClefProduit)      INCLUDE (MontantFinal, CoutAchat, Quantite);
CREATE INDEX IX_Fait_Client   ON dw.FaitVenteProduits (ClefClient);
GO

/* ---------- Zone de transit (staging) : image brute du fichier CSV ---------- */
CREATE TABLE stg.VenteBrute (
    IDPaiement             NVARCHAR(200) NULL,
    DatePaiement           NVARCHAR(200) NULL,
    HeurePaiement          NVARCHAR(200) NULL,
    NumeroCaisse           NVARCHAR(200) NULL,
    TypeCaisse             NVARCHAR(200) NULL,
    NumeroMagasin          NVARCHAR(200) NULL,
    NomMagasin             NVARCHAR(200) NULL,
    Rue                    NVARCHAR(200) NULL,
    Ville                  NVARCHAR(200) NULL,
    Departement            NVARCHAR(200) NULL,
    Pays                   NVARCHAR(200) NULL,
    CodePostal             NVARCHAR(200) NULL,
    Directeur              NVARCHAR(200) NULL,
    Zone                   NVARCHAR(200) NULL,
    ZonePrecedente         NVARCHAR(200) NULL,
    Region                 NVARCHAR(200) NULL,
    RegionPrecedente       NVARCHAR(200) NULL,
    DatePremiereOuverture  NVARCHAR(200) NULL,
    DateDerniereRenovation NVARCHAR(200) NULL,
    CodePromotion          NVARCHAR(200) NULL,
    NomPromotion           NVARCHAR(200) NULL,
    TypePromotion          NVARCHAR(200) NULL,
    DateDebutPromotion     NVARCHAR(200) NULL,
    DateFinPromotion       NVARCHAR(200) NULL,
    CodeProduit            NVARCHAR(200) NULL,
    DescriptionProduit     NVARCHAR(200) NULL,
    MarqueProduit          NVARCHAR(200) NULL,
    SousSousCategorie      NVARCHAR(200) NULL,
    SousCategorie          NVARCHAR(200) NULL,
    Categorie              NVARCHAR(200) NULL,
    Rayon                  NVARCHAR(200) NULL,
    PrixRecommande         NVARCHAR(200) NULL,
    Rangee                 NVARCHAR(200) NULL,
    Secteur                NVARCHAR(200) NULL,
    Etagere                NVARCHAR(200) NULL,
    NumeroCarteClient      NVARCHAR(200) NULL,
    NomClient              NVARCHAR(200) NULL,
    PrenomClient           NVARCHAR(200) NULL,
    CodePostalClient       NVARCHAR(200) NULL,
    VilleClient            NVARCHAR(200) NULL,
    AdresseClient          NVARCHAR(200) NULL,
    DateCarteFidelite      NVARCHAR(200) NULL,
    DateNaissanceClient    NVARCHAR(200) NULL,
    SexeClient             NVARCHAR(200) NULL,
    StatutMarital          NVARCHAR(200) NULL,
    NombreEnfants          NVARCHAR(200) NULL,
    RevenusFoyer           NVARCHAR(200) NULL,
    CodePaiement           NVARCHAR(200) NULL,
    DescriptionPaiement    NVARCHAR(200) NULL,
    TypePaiement           NVARCHAR(200) NULL,
    Quantite               NVARCHAR(200) NULL,
    MontantUnitaire        NVARCHAR(200) NULL,
    CoutAchat              NVARCHAR(200) NULL,
    Reduction              NVARCHAR(200) NULL
);
GO
