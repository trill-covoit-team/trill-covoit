# TRILL Covoit’

Application mobile de covoiturage quotidien et occasionnel, avec un partage transparent des frais, réalisée dans le cadre de la SAE du semestre 5 du BUT Informatique.

## Fonctionnalités prévues

- **Comptes et profils** : inscription, connexion et validation de l’adresse email.
- **Véhicules et trajets** : gestion des véhicules et publication d’offres de covoiturage.
- **Recherche et réservations** : recherche de trajets, demande de place et gestion des demandes par le conducteur.
- **Partage des frais** : estimation des participations et paiements simulés ou en environnement de test, sans argent réel.

Le projet est en cours de développement.

## Stack technique

- **Application mobile** : Dart / Flutter (Android et iOS).
- **API** : Java 21 / Spring Boot 4.1.1.
- **Base de données** : PostgreSQL, migrations avec Flyway.
- **Environnement local** : Docker Compose, Maven Wrapper.

## Structure du dépôt

- [`backend/`](backend/README.md) : API REST Spring Boot.
- [`frontend/`](frontend/) : application mobile Flutter.
- `compose.yaml` & `.env.example` : configuration de l’environnement local partagé.

## Démarrage

### Prérequis

- JDK 21.
- Docker (avec Docker Compose) ou un serveur PostgreSQL.
- Flutter (Dart 3.11.4 ou version 3.x ultérieure) et un appareil ou émulateur configuré.

### Lancer en local

1. Cloner le dépôt et créer le fichier `.env` à la racine :

```bash
git clone https://github.com/trill-covoit-team/trill-covoit.git
cd trill-covoit
cp .env.example .env
```

2. Lancer le backend (voir [backend/README.md](backend/README.md) pour la configuration détaillée ; sous Windows PowerShell, remplacer `./mvnw` par `.\mvnw.cmd`) :

```bash
cd backend
./mvnw spring-boot:run
```

3. Lancer le frontend depuis la racine du dépôt, dans un second terminal :

```bash
cd frontend
flutter pub get
flutter run
```

## Équipe

- Thibault Lenoir
- Raphaël Valiere
- Ian Bin Syahrul Azlan
- Leul Mulugeta
- Lucas Récan
