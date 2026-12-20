# Rapport de parité Relay iOS

Date : 20 décembre 2026.

## Audit

Le dépôt web reste la source de vérité. Navigation réelle : Dashboard, Ask Relay, À traiter, Entreprises, Personnes, Opportunités, Listes, Tâches, Messages, Réunions, Notes, Séquences, Qualité des données, Skills, Corbeille, Engagements, Réalisation, Contradictions, Portails, Automatisations, Rapports, Paramètres, Intégrations, Recherche.

Les API CRM authentifiées utilisaient uniquement les cookies. Un adaptateur Bearer utilisateur a été ajouté sans contourner `getUser()`, la MFA, le membership ni RLS.

## Implémenté dans l’app iOS

- Projet SwiftUI iOS 17, Swift 6, MVVM, SDK Supabase.
- Design system aligné sur `data-relay-ui` : accent `#2783de`, surfaces, bordures, boutons.
- Connexion, restauration de session, MFA TOTP, reset mot de passe, déconnexion.
- Sélection d’espace via `GET /api/workspaces`.
- Onglets Accueil, CRM, Tâches, Ask Relay, Plus.
- Listes Personnes / Entreprises / Opportunités / objets personnalisés, création et fiche.
- Pipelines en colonnes à partir des étapes réellement présentes sur les opportunités.
- Tâches, notes, engagements (preuve exigée avant `done`), contradictions, réalisation, réunions, messages, séquences, documents, listes.
- Recherche, notifications in-app, dashboard / priorités.
- Ask Relay en NDJSON sur `/api/[workspace]/assistant`.
- Cache SwiftData et indication hors ligne.
- Deep link `relay://`.

## Non terminé / limité

- APNs : aucune infrastructure push dans le backend.
- Canvas d’automatisation, éditeur de rapports, OAuth Gmail/Outlook, facturation Stripe, MCP : lecture ou accès, pas la parité complète du web.
- File d’écritures hors ligne : cache de lecture présent ; les mutations hors ligne ne sont pas toutes rejouées.
- La production Vercel n’a pas encore l’adaptateur Bearer : les appels CRM authentifiés depuis l’iPhone nécessitent le déploiement de cette branche.
- Aucun compte de test n’était disponible pour charger des fiches CRM réelles.

## Backend

- `src/lib/supabase/native-bearer.ts`
- `src/lib/supabase/server.ts` accepte `Authorization: Bearer <JWT utilisateur>`
- `src/lib/supabase/mfa.ts` lit `aal` depuis le JWT natif
- Aucune nouvelle table, aucune clé secrète exposée

## Tests exécutés

- `npx vitest run src/lib/supabase/native-bearer.test.ts src/lib/supabase/mfa.test.ts src/lib/api/context.test.ts` : 10 tests OK
- `npm run typecheck` : OK
- `xcodebuild … build` iPhone 18 Pro simulateur : BUILD SUCCEEDED
- `RelayTests` : 4 tests OK
- `RelayUITests` login : OK
- Production `GET /api/health` : 200
- Production `GET /api/workspaces` sans auth : 401
- Production Supabase Auth avec identifiants invalides : `invalid_credentials`

## Sécurité

- Seule la clé publishable publique est dans l’app.
- Les jetons restent gérés par le SDK Supabase / Keychain.
- Les workspace IDs restent revérifiés côté serveur.
