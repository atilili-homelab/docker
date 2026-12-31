# Stacks

Une stack par dossier, déclarée dans `komodo/stacks.toml`.

## Swarm

| Stack             | Rôle                                     | Exposition                      |
| ----------------- | ---------------------------------------- | ------------------------------- |
| `traefik`         | reverse proxy                            | point d'entrée                  |
| `authelia`        | SSO, LLDAP, PostgreSQL                   | internet ; LLDAP en LAN only    |
| `crowdsec`        | IDS, bouncer dans Traefik                | interne                         |
| `komodo`          | orchestrateur                            | LAN only ; webhooks             |
| `vaultwarden`     | mots de passe                            | internet ; `/admin` en LAN only |
| `immich`          | photos                                   | internet                        |
| `bookstack`       | wiki                                     | internet                        |
| `tracearr`        | stats de lecture                         | internet                        |
| `mediarr`         | Prowlarr, Radarr, Sonarr, Bazarr, Seerr… | LAN + SSO ; Seerr sur internet  |
| `wizarr`          | invitations Jellyfin                     | invitations seules sur internet |
| `notify`          | ntfy, Apprise                            | ntfy sur internet               |
| `monitoring`      | Prometheus, Loki, Grafana, Alloy         | LAN only                        |
| `retranscription` | retranscription de réunions              | LAN only                        |
| `cloudflare-ddns` | IP publique dans le DNS                  | aucune                          |

Placement par label de nœud. Toutes les bases sont sur le même nœud.

### Retranscription

- **Base** : dans la sauvegarde nocturne, comme les autres.
- **Enregistrements** : sur le NAS, hors PBS. S'ils sont perdus, le texte et les
  corrections restent dans la base.
- **Migrations** : jamais au démarrage. À chaque version, sauvegarder la base
  (`sudo db-backup` sur `dozer`), merger, puis lancer sur `niobe`, dans les
  5 minutes :

```bash
docker exec $(docker ps -q -f label=com.docker.swarm.service.name=retranscription_retranscription) \
  python -m django migrate --noinput
```

Passé ce délai, Swarm revient à la version précédente : relancer un « Deploy ».

### Agent de retranscription

`retranscription_agent` tourne sur `deus`, sous Podman 4.9 sans systemd.

- **Déploiement** : à la main dans Komodo. Chaque « Deploy » recrée les moteurs
  et coupe un calcul en cours. Le `_` du nom exclut la stack de « Deploy on
  push ».
- **Version** : la même que le serveur. Renovate met les images dans une seule
  PR ; y recopier `compose.agent.yml`, `compose.wsl2.yml` et `start-wsl2.sh`
  depuis le nouveau tag de `yoann/retranscription`. Déployer l'agent après la
  migration.
- **Jeton de l'agent** : `/home/yoann/retranscription/agent`, déposé à la main.
- **Redémarrage** : `~/demarrage.sh` lance le `start-wsl2.sh` du clone
  (`~/.komodo/repos/docker/retranscription_agent/`). Le script ne relance que
  les conteneurs créés depuis son propre dossier.
- **Images** : téléchargées par `podman pull` dans le `pre_deploy` de la stack.
  « Pull » dans Komodo passe par Compose et échoue (`invalid username/password`).
- **`setrlimit RLIMIT_NPROC` au démarrage** : Podman a figé dans le conteneur
  une limite que la machine n'accorde plus. Relancer un « Deploy ».

## Hors Swarm

| Stack                   | Hôte           | Pourquoi                                |
| ----------------------- | -------------- | --------------------------------------- |
| `jellyfin`              | `link`         | transcodage GPU, non supporté par Swarm |
| `seedbox`               | `merovingian`  | qBittorrent dans le réseau de gluetun   |
| `mailcow`               | `persephone`   | structure et outil d'update propres     |
| `forgejo`               | `controlplane` | sur le VPS, indépendant du cluster      |
| `gatus`                 | `controlplane` | monitoring depuis l'extérieur           |
| `traefik-vps`           | `controlplane` | reverse proxy du VPS                    |
| `retranscription_agent` | `deus`         | GPU, machine hors du cluster            |

## Mailcow

Clone du dépôt officiel, adopté par Komodo (`files_on_host`) pour la visibilité.
Une action Komodo signale les nouvelles releases, l'update se fait avec
`update.sh`.
