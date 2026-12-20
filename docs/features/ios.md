# Relay pour iOS

Application native SwiftUI dans [`ios/`](../../ios). Elle réutilise le backend Next.js, Supabase Auth, les memberships, RLS et les routes `/api/[workspace]/…`. Il n’y a pas de second CRM ni de données fictives.

## Authentification

Le web conserve les cookies. L’iPhone envoie `Authorization: Bearer <access_token>`. `src/lib/supabase/server.ts` distingue trois états : header absent → cookies ; Bearer JWT bien formé → `getUser(token)` obligatoire et PostgREST lié à ce JWT pour RLS ; header présent mais incorrect → HTTP 401. Un `Authorization` invalide n’est jamais remplacé par les cookies. `context()` revérifie ensuite la MFA et le membership.

La clé embarquée est la clé publishable déjà exposée par le client web. Aucune clé secrète serveur n’est dans l’app.

L’écran de connexion iOS reprend les textes du web (`Heureux de vous retrouver`) avec un formulaire groupé, l’AutoFill du trousseau, l’affichage du mot de passe et le même accent `#2783de`.

Ask Relay suit la conversation web et le fil d’un chat iPhone : barre de saisie en pilule posée au-dessus des icônes, sans suggestions en dessous, bulle utilisateur, réponse sans cadre, ligne `Réflexion` puis `Réfléchi pendant N s`, et bouton d’arrêt pendant la réponse. Le menu ouvre une sidebar sombre avec les onglets Relay, la recherche et les discussions récentes. Le logo du compte, en Liquid Glass, ouvre le menu du compte ; Paramètres ouvre l’écran de réglages. L’avatar et le bouton Chat sont sur la même ligne en bas de la sidebar. Le bouton Chat est compact et placé à droite. Le bas de l’écran reprend celui de Claude : icônes seules posées sur le fond de la page, sans barre ni libellé. L’onglet actif est une icône pleine sur un fond gris arrondi. Le + de la sidebar Ask Relay ouvre « Créer un nouveau Bot » : nom, forme et couleur, puis une conversation dédiée à ce Bot. En haut de cette conversation, l’icône du Bot et son nom remplacent le titre. Le nom, la forme et la couleur restent sur l’appareil. Fermer la sidebar ramène le chat, place le curseur dans la barre et ouvre le clavier. La barre du haut est la toolbar Liquid Glass : le menu à gauche, le titre au centre, et à droite le crayon puis les trois points dans la même capsule. Le crayon ouvre une nouvelle discussion. Les trois points ouvrent Nouvelle discussion, Modifier le Bot quand un Bot est ouvert, et Discussions. La barre de saisie reprend celle de Claude : + à gauche, « Demander à… », et le micro à droite. Dès que l’on écrit, le micro disparaît et le bouton d’envoi apparaît. Le micro dicte le message. Il n’y a pas d’enregistreur vocal.

## Lancer

```sh
cd ios
xcodegen generate
open Relay.xcodeproj
```

Puis compiler le schéma Relay sur un simulateur iPhone.

## Pages

L’onglet Plus ouvre des écrans natifs pour À traiter, Notes, Engagements, Réalisation, Contradictions, Réunions, Messages, Séquences, Documents, Qualité des données, Skills, Corbeille, Automatisations, Modèles, Rapports, Portails, Intégrations, Recherche, Notifications, Pipelines et Paramètres.

Les Paramètres reprennent les sections du web : Profil, Apparence, Emails et calendriers, Intelligence des réunions, Sécurité, Notifications, Ask Relay, Général, Membres et accès, Objets et champs, Utilisation, Facturation, Intégrations, Développeurs et Historique d’activité. Chaque écran lit et écrit les mêmes API authentifiées. Les modifications d’espace, de membres, de champs, de clés et de facturation restent réservées aux administrateurs, et le serveur revérifie le rôle. Une clé API ou un lien d’invitation n’est affiché qu’au moment de sa création.

## Limites actuelles

- Pas d’APNs : le backend n’a que des notifications in-app.
- Les canvas d’automatisation, le constructeur de rapports et la connexion OAuth restent plus complets sur le web ; l’iOS lit les mêmes API.
- Un compte Relay réel est nécessaire pour charger les fiches de production.
