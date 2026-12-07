# discourse-music-onebox

Plugin Discourse qui remplace le lecteur natif (ou l'absence de onebox) des liens d'album Deezer, Apple Music, Spotify, Bandcamp et Qobuz par une carte texte uniforme : pochette, groupe, album, année, et des liens vers les 4 autres plateformes.

```
https://www.deezer.com/album/<id>
https://music.apple.com/<pays>/album/<slug>/<id>
https://open.spotify.com/album/<id>
https://<artiste>.bandcamp.com/album/<slug>
https://open.qobuz.com/album/<id>
```

## Ce qui est affiché

- **Groupe, titre de l'album, pochette** : toujours, via l'API (officielle ou non selon la plateforme, voir plus bas) de la plateforme source.
- **Année** : toujours, sauf pour Spotify (leur page publique n'expose jamais cette donnée — un recoupement best-effort via [MusicBrainz](https://musicbrainz.org) est tenté, l'année n'est affichée que si la correspondance est très fiable).
- **Logos des 5 plateformes**, toujours dans l'ordre Qobuz / Spotify / Deezer / Bandcamp / Apple Music :
  - la plateforme source pointe vers le lien exact posté
  - les 4 autres pointent vers l'équivalent trouvé (recherche par artiste + titre, avec vérification stricte des deux) si disponible
  - à défaut, vers une recherche sur cette plateforme (aucun lien approximatif n'est jamais affiché comme s'il était exact)

Spotify n'est **jamais** utilisé comme cible (voir « Limites » ci-dessous) : son logo pointe toujours vers une recherche, sauf quand c'est lui la plateforme source.

## Comment ça marche

Aucune des 5 plateformes n'expose d'API publique documentée couvrant tout ce dont ce plugin a besoin. Chaque intégration a donc sa propre approche :

| Plateforme | Source des métadonnées | Recherche cross-plateforme |
|---|---|---|
| Deezer | API publique officielle | API publique officielle |
| Apple Music | API iTunes Lookup (publique, sans clé) | Recherche par artiste (`entity=musicArtist`) puis discographie complète (la recherche par mots-clés d'Apple est peu fiable, voir le code) |
| Spotify | Page d'*embed* publique (`open.spotify.com/embed/album/<id>`), non documentée mais sans authentification | Jamais de correspondance exacte (voir Limites) |
| Bandcamp | Balises meta de la page (`og:title`, `og:image`, description) | Endpoint de recherche interne non documenté (`bcsearch_public_api`), utilisé par leur propre barre de recherche |
| Qobuz | Endpoint interne du widget public (`widget/getAlbumById`), non documenté, nécessite un `app_id` extrait du bundle JS du widget | Page de recherche HTML du site principal, parsée |

Ces dépendances non-officielles (Qobuz, Bandcamp, la page d'embed Spotify) peuvent casser sans préavis si ces sites changent leur implémentation.

## Limites connues

- **Spotify n'est jamais une cible retrouvée depuis une autre plateforme.** Spotify n'expose aucun moyen de recherche public sans passer par leur API Web officielle (nécessite que le compte développeur propriétaire de l'app ait un abonnement Premium), ou par un mécanisme de token anonyme dont la réponse indique explicitement que son usage détourné de ce contexte est interdit par leurs conditions d'utilisation. On ne construit donc qu'un lien de recherche pour Spotify quand ce n'est pas la plateforme source.
- **YouTube / YouTube Music ne sont pas pris en charge.** Aucune donnée fiable (ni artiste, ni année) n'est disponible publiquement pour ce format d'URL.
- **Domaines personnalisés Bandcamp** (ex. `musique.artiste.com` au lieu de `artiste.bandcamp.com`) non pris en charge : seul le sous-domaine standard `*.bandcamp.com` est détecté.
- **Couverture variable de la recherche cross-plateforme** selon la disponibilité de l'album sur chaque catalogue (un album très confidentiel peut ne pas exister sur Qobuz, par exemple).
- Génération de la carte plus lente qu'un onebox simple : jusqu'à ~5 requêtes HTTP externes sont nécessaires (1 pour les métadonnées de la source, jusqu'à 4 en parallèle pour les autres plateformes).

## Installation (forum de production)

1. Dans `containers/app.yml`, section `hooks > after_code`, ajouter la ligne `git clone` du plugin sous celle de `docker_manager`, dans le bloc existant :
   ```yaml
   hooks:
     after_code:
       - exec:
           cd: $home/plugins
           cmd:
             - git clone https://github.com/discourse/docker_manager.git
             - git clone https://github.com/devinfafara/discourse-music-onebox.git
   ```
   Le dépôt est public : aucun token n'est nécessaire.
2. Reconstruire le container depuis le dossier d'installation de Discourse :
   ```
   cd /var/discourse && ./launcher rebuild app
   ```

Le plugin est actif dès le rebuild terminé. Il se désactive sans rebuild dans Admin > Paramètres, réglage `music_onebox_enabled`. Les posts déjà publiés gardent leur rendu (voir « Note sur le cache »).

## Installation en dev local

Copier (ou lier) le dossier du plugin dans `plugins/` du checkout Discourse, puis redémarrer le serveur Rails.

## Note sur le cache

Le rendu d'un onebox est enregistré dans le HTML du post au moment de sa publication. Après l'installation ou une mise à jour du plugin :

- **Les posts déjà publiés gardent leur ancien rendu**, sans limite de durée. Pour les mettre à jour : modifier le post, utiliser « Reconstruire le HTML » dans le menu admin du post, ou en masse :
  ```
  cd /var/discourse && ./launcher enter app
  rake posts:rebake_match["deezer.com/album"]
  ```
  (à répéter pour `music.apple.com`, `open.spotify.com/album`, `bandcamp.com/album`, `open.qobuz.com/album`).
- **Un nouveau post contenant une URL déjà vue** dans les dernières 24h réutilise le rendu en cache.
- Un échec de rendu est mis en cache 1h, un rendu vide 1 minute : retester immédiatement la même URL ne prouve rien.

Pour tester juste après une installation, poster un lien d'album qui n'a jamais été partagé.
