<!-- markdownlint-disable-next-line -->
![marketing_assets_banner](https://github.com/user-attachments/assets/b8b4ae5c-06bb-46a7-8d94-903a04595036)
[![GitHub License](https://img.shields.io/github/license/indifferentbroccoli/dayz-server-docker?style=for-the-badge&color=6aa84f)](https://github.com/indifferentbroccoli/dayz-server-docker/blob/main/LICENSE)
[![GitHub Release](https://img.shields.io/github/v/release/indifferentbroccoli/dayz-server-docker?style=for-the-badge&color=6aa84f)](https://github.com/indifferentbroccoli/dayz-server-docker/releases)
[![GitHub Repo stars](https://img.shields.io/github/stars/indifferentbroccoli/dayz-server-docker?style=for-the-badge&color=6aa84f)](https://github.com/indifferentbroccoli/dayz-server-docker)
[![Discord](https://img.shields.io/discord/798321161082896395?style=for-the-badge&label=Discord&labelColor=5865F2&color=6aa84f)](https://discord.gg/indifferentbroccoli)
[![Docker Pulls](https://img.shields.io/docker/pulls/indifferentbroccoli/dayz-server-docker?style=for-the-badge&color=6aa84f)](https://hub.docker.com/r/indifferentbroccoli/dayz-server-docker)

Game server hosting

Fast RAM, high-speed internet

Eat lag for breakfast

[Try our DayZ server hosting free for 2 days!](https://indifferentbroccoli.com/dayz-server-hosting)

## DayZ Dedicated Server Docker

A Docker container for running a DayZ dedicated server. Server files are downloaded with [steamcmd](https://developer.valvesoftware.com/wiki/SteamCMD). Downloading server files and mods requires a steam account that owns DayZ.

## Server Requirements

| Resource | Minimum | Recommended |
|----------|---------|-------------|
| CPU      | 4 cores | 6+ cores    |
| RAM      | 6GB     | 12+GB       |
| Storage  | 2.5GB   | 5+GB        |

## How to use

Copy the .env.example file to a new file called .env. Then use either `docker compose` or `docker run`

> [!IMPORTANT]
> The server runs as user and group 1000, not root. The folder you mount must be owned by that user, for example `sudo chown -R 1000:1000 ./data`.
> To use a different id, set `user: "1001:1001"` in docker compose or `--user 1001:1001` with docker run, and give your folder to that id instead.

> [!IMPORTANT]
> Port 2306 is optional and only needed if enabling BattlEye rcon.

### Docker compose

```yaml
services:
  dayz:
    platform: linux/amd64
    image: indifferentbroccoli/dayz-server-docker
    restart: unless-stopped
    container_name: dayz
    stop_grace_period: 30s
    ports:
      - 2302:2302/udp
      - 27016:27016/udp
      - 2306:2306/udp 
    env_file:
      - .env
    volumes:
      - ./data:/dayz
```

Then run:

```bash
docker compose up -d
```

### Docker Run

```bash
docker run -d \
    --restart unless-stopped \
    --name dayz \
    --stop-timeout 30 \
    -p 2302:2302/udp \
    -p 27016:27016/udp \
    -p 2306:2306/udp \
    --env-file .env \
    -v ./data:/dayz \
    indifferentbroccoli/dayz-server-docker
```

## Environment Variables

| Variable                | Default                                    | Info                                                                             |
|-------------------------|--------------------------------------------|----------------------------------------------------------------------------------|
| SERVER_NAME             | Indifferent Broccoli DayZ Server           | Name shown in the server browser                                                 |
| SERVER_PASSWORD         |                                            | Optional: Password required to join. Leave empty for no password                           |
| SERVER_ADMIN_PASSWORD   | ChangeMe                                   | Password required to become admin.                                               |
| STEAM_LOGIN_MODE        | interactive                                | How the login is handled `automated` or `interactive`.                           |
| STEAM_USER              |                                            | Steam Username required to download server files and mods.                       |
| STEAM_PASSWORD          |                                            | Optional: Steam account password.                                                |
| MAX_PLAYERS             | 60                                         | Maximum number of players                                                        |
| MISSION_TEMPLATE        | dayzOffline.chernarusplus                  | Mission template for the server.                                                 |
| PORT                    | 2302                                       | Game port. Must match the published host port                                    |
| ENABLE_BATTLEYE         | false                                      | Optional: Enables BattlEye RCon                                                                 |
| RCON_PORT               | 2306                                       | Optional: BattlEye RCon, not Source RCON                                |
| RCON_PASSWORD           |                                            | Optional: Password needed to connect with BattlEye rcon. Must be set to enable rcon.     |
| UPDATE_ON_START         | false                                      | Set to `true` to update on every start (requires steam login)      |
| STEAM_BRANCH            | stable                                     | Steam branch to install, only `stable` or `experimental` are available.          |
| BACKUPS_TO_KEEP         | 2                                          | Maximum number of backups that are kept on the server the oldest is deleted.     |
| MODS                    |                                            | Optional: Steam Workshop Mod IDs separated by semicolons, e.g. `6411576;6366173` |
| SERVER_MODS             |                                            | Optional: Workshop Mods that are ONLY loaded by the server                       |
| EXTRA_ARGS              |                                            | Optional: Other server arguments can be added here like `-freezeCheck`           |

## Server Settings

Settings can be edited in the files directly, however if they're set in the .env it will overwrite the config file. 

## Steam Login

A steam account that owns dayz is required to download both the server files and mods, if you set `UPDATE_ON_START` to `false` and do not intend to use mods, you can remove your `STEAM_USER` from the .env _after_ the server is initially downloaded. 

Steam Login has two modes, interactive and automated. 

### interactive
In interactive mode, it is intended that you supply your steam username via the .env file. On first startup you will want to start your server in interactive mode with 

```bash
docker compose run --rm --service-ports dayz  
```  
  
or  

```bash
docker run -it --rm \
  -p 2302:2302/udp \
  -p 27016:27016/udp \
  -p 2306:2306/udp \
  --env-file .env \
  -v ./data:/dayz \
  indifferentbroccoli/dayz-server-docker
```
The server will start loading and steamcmd will ask for your password, input it inline and then if you have steam guard enabled approve the login request. This login will then be cached on the server in the bind mount under `./data/Steam`. Then start the server normally with `compose up -d` or `docker run`. 

### automated

> [!WARNING]
> We do not suggest using this method with your standard steam account. 

In automated mode, it is intended that you supply both the steam account username and password via env variables and disable steam guard. If steam guard is enabled, it will ask for approval for every login regardless. 

## BattlEye RCON

Connecting with rcon requires the use of a specific rcon client for battle eye, normal source rcon clients do not work. The image is shipped with [bercon-cli](https://github.com/WoozyMasta/bercon-cli) so you can use the internal bercon if you'd like. e.g. `docker exec dayz bercon-cli -p 2306 -P <pw> players`

## Backups and Saves
### Backups
Backups can be found in `./data/backups`. All saves are backed up before every start of the server and the oldest are deleted keeping `$BACKUPS_TO_KEEP` on the server. 

### Saves
Saves are located in `./data/server-files/mpmissions/<mission>/storage_1`.

## Port Forwarding

Forward the following ports to your server:

* `2302/udp` - Game port
* `27016/udp` - Query port
* `2306/udp` - Optional: BattlEye Rcon

## Support

For issues and questions:
* GitHub Issues: [Report an issue](https://github.com/indifferentbroccoli/dayz-server-docker/issues)
* Game Server Hosting: [indifferentbroccoli.com](https://indifferentbroccoli.com)
