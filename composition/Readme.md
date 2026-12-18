```sh
cd composition/movie-api-pg
docker compose up  # create and start

docker compose down # stop and remove all

docker compose up -d
docker compose ps
docker compose logs db
docker compose start|stop|restart db
docker compose exec -it db bash


docker compose up -d  # create and start not already created containers
docker compose up -d admindb
docker compose down admindb
```

## Network
```sh
docker network ls 
docker network inspect 
docker network inspect movie-api-pg_default
docker inspect movie-api-pg-dbadmin-1  # DNS
docker compose exec -it db bash 
    hostname
```

## Synchronisation des containers

Par défaut, `docker compose up` démarre les containers dans l'ordre de dépendance
déclaré, mais sans attendre que le service soit réellement **prêt** à l'intérieur
(ex: Postgres qui a démarré le process mais n'accepte pas encore les connexions).
`depends_on` + `healthcheck` permettent de fiabiliser ce démarrage.

### depends_on

Forme courte (ordre de démarrage seulement, pas d'attente de disponibilité) :
```yaml
services:
  api:
    depends_on:
      - db
```

Forme longue avec condition (nécessite un `healthcheck` sur le service attendu) :
```yaml
services:
  api:
    depends_on:
      db:
        condition: service_healthy   # attend que db soit "healthy"
      # condition: service_started            # defaut (= forme courte)
      # condition: service_completed_successfully  # pour un job/init container
```

### healthcheck

Définit comment Docker sonde périodiquement l'état du container (résultat visible
dans `docker compose ps` : `healthy` / `unhealthy` / `starting`).

```yaml
services:
  db:
    image: postgres:18
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${DB_USER:-umovie} -d ${DB_NAME:-dbmovie}"]
      interval: 5s     # frequence des sondes
      timeout: 3s      # delai max d'une sonde
      retries: 5       # echecs consecutifs avant unhealthy
      start_period: 10s  # periode de grace au demarrage (echecs non comptés)

  api:
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/ready"]
      interval: 5s
      timeout: 3s
      retries: 5
      start_period: 5s
```

`test` accepte 3 formes :
- `["CMD", "exe", "arg1", ...]` : exec direct, pas de shell (pas de `$VAR`, `|`, `&&`...).
- `["CMD-SHELL", "commande"]` : exécutée via `/bin/sh -c "commande"` → permet variables
  d'env, pipes, `&&`/`||` (utilisé ci-dessus pour `pg_isready` qui a besoin de `$DB_USER`).
- `["NONE"]` : désactive un healthcheck hérité de l'image de base.

Commandes utiles :
```sh
docker compose ps                                        # colonne STATUS : (healthy)/(unhealthy)
docker inspect --format='{{json .State.Health}}' dbmoviepg | jq
docker inspect --format='{{.State.Health.Status}}' dbmoviepg
```

### Readiness (bonus)

Docker ne distingue pas *liveness* (le process tourne) et *readiness* (le service
peut répondre) : il n'y a qu'un seul `healthcheck` par container, contrairement à
Kubernetes qui a `livenessProbe` et `readinessProbe` séparées.

Dans l'API movie (cf. section [Tests API](#tests-api)), les routes `/alive` et
`/ready` existent déjà côté application :
- `/alive` → liveness : le process web répond.
- `/ready` → readiness : le process répond **et** la dépendance (ex: connexion DB)
  est fonctionnelle.

C'est donc `/ready` qu'il faut utiliser dans le `healthcheck` de `api` pour que
`depends_on: condition: service_healthy` d'un éventuel service en aval soit fiable.

### Init container

Docker Compose n'a pas de notion native d'*init container* (contrairement à un Pod
Kubernetes). On obtient le même résultat avec un service classique qui s'exécute
une fois, se termine, et dont les autres services dépendent via
`condition: service_completed_successfully` :

```yaml
services:
  db-migrate:
    image: ${API_IMAGE:-movieapi}:${API_TAG:-4.0}
    command: ["python", "migrate.py"]   # tache ponctuelle (migration, seed...)
    restart: "no"                       # ne doit pas redemarrer en boucle
    environment:
      DB_URL: postgresql+psycopg2://${DB_USER:-umovie}:${DB_PASSWORD}@db:5432/${DB_NAME:-dbmovie}
    depends_on:
      db:
        condition: service_healthy
    networks:
      - network-stack

  api:
    depends_on:
      db-migrate:
        condition: service_completed_successfully   # attend un exit code 0
    ...
```

`docker compose up` démarre alors `api` seulement après que `db-migrate` se soit
terminé avec succès (exit code 0). Un exit code non nul bloque le démarrage de
`api` et laisse `db-migrate` en statut `exited (code)`.

```sh
docker compose up -d
docker compose ps                 # db-migrate apparait "Exited (0)"
docker compose logs db-migrate
```

## Diagnostic
```sh
docker compose logs dbadmin
docker compose logs api
docker compose logs db

docker compose exec -it db bash
    ls /docker-entrypoint-initdb.d/
    ps -aux
    psql -U umovie -d dbmovie
        \l
        \d
        select count(*) from movie;
docker compose exec -it db psql -U umovie -d dbmovie
    \l
docker compose exec -it db psql -U umovie -d dbmovie -c "select count(*) from movie"

docker compose exec -it api bash
    apt update
    apt install procps psmisc iproute2 curl
    ps -aux
    ss -plantu
    curl localhost:8080
    curl localhost:8080/movies/


docker run -it --rm postgres:19 bash
    psql -U umovie -d dbmovie -p 5432 -h 172.23.0.2  # apres inspect du conteneur db
        # fail car réseaux cloisonnés

docker run -it --rm --network movie-api-pg_default postgres:19 bash
    psql -U umovie -d dbmovie -p 5432 -h 172.23.0.2  # OK
    psql -U umovie -d dbmovie -p 5432 -h db
    psql -U umovie -d dbmovie -p 5432 -h db.private.local
        \l
        \d
        select count(*) from movie;
    
docker run -it --rm --network movie-api-pg_default curlimages/curl api:8080/movies/
docker run -it --rm --network movie-api-pg_default curlimages/curl api.private.local:8080/movies/
```

Apres reconfig du réseau
```sh
docker run -it --rm --network movienetpg curlimages/curl api:8080/persons/1
docker run -it --rm --network movienetpg curlimages/curl api:8080/movies/5257
```

## Tests API

Les commandes ci-dessous lancent un conteneur jetable `curlimages/curl` sur le réseau `movieapipg`
pour interroger l'api (service `api`, v4). Adapter les ids (`movie_id`, `person_id`) aux données
réellement chargées en base.

### Probe
```sh
docker run -it --rm --network movienetpg curlimages/curl api:8080/alive
docker run -it --rm --network movienetpg curlimages/curl api:8080/ready
```

### Lecture (GET)
```sh
docker run -it --rm --network movienetpg curlimages/curl api:8080/persons/
docker run -it --rm --network movienetpg curlimages/curl api:8080/persons/1
docker run -it --rm --network movienetpg curlimages/curl api:8080/persons/1/movies-directed
docker run -it --rm --network movienetpg curlimages/curl api:8080/persons/1/movies-played

docker run -it --rm --network movienetpg curlimages/curl api:8080/movies/
docker run -it --rm --network movienetpg curlimages/curl api:8080/movies/5257
docker run -it --rm --network movienetpg curlimages/curl api:8080/movies/5257/actors
```

### Création (POST)
curl -X 'POST' \
  'http://localhost:9999/movies/' \
  -H 'accept: */*' \
  -H 'Content-Type: application/json' \
  -d '{
  "title": "Dune: Part Three",
  "year": 2026,
  "duration": 150,
  "director_id": 898288
}'


```sh
docker run -it --rm --network movienetpg curlimages/curl -X POST api:8080/persons/ -H "Content-Type: application/json" -d "{\"name\":\"Jean Dupont\",\"birthdate\":null}"

docker run -it --rm --network movienetpg curlimages/curl -X POST api:8080/movies/ -H "Content-Type: application/json" -d '{"title":"Dune: Part Three","year":2026,"duration":150,"director_id":898288}'
docker run -it --rm --network movienetpg curlimages/curl api:8080/movies/30825739

# ajoute l'acteur (person_id) au casting du film (movie_id)
docker run -it --rm --network movienetpg curlimages/curl -X POST api:8080/movies/5257/actors/1 -H "Content-Type: application/json" -d "{\"role\":\"Le heros\"}"

# 409 attendu si l'acteur est deja dans le casting
docker run -it --rm --network movienetpg curlimages/curl -X POST api:8080/movies/5257/actors/1 -H "Content-Type: application/json" -d "{\"role\":\"Le heros\"}"
```

### Mise à jour (PUT)
```sh
docker run -it --rm --network movienetpg curlimages/curl -X PUT api:8080/movies/5257/director/1
```

### Suppression (DELETE)
```sh
docker run -it --rm --network movienetpg curlimages/curl -X DELETE api:8080/movies/5257/director

docker run -it --rm --network movienetpg curlimages/curl -X DELETE api:8080/movies/5257/actors/1

# 404 attendu, l'acteur n'est plus dans le casting
docker run -it --rm --network movienetpg curlimages/curl -X DELETE api:8080/movies/5257/actors/1
```



## Variables et test Composition
```sh
# 1. En ligne de commande
docker compose -p monprojet up -d

# 2. Variable d'environnement (dans le shell ou dans le .env)
export COMPOSE_PROJECT_NAME=monprojet
export COMPOSE_FILE=compose.yml:compose.prod.yml
export COMPOSE_ENV_FILES=.env,.env.prod
export COMPOSE_PROFILES=monitoring
docker compose config -q && echo OK

COMPOSE_PATH_SEPARATOR=,
COMPOSE_FILE=compose.yml,compose.prod.yml
```

```sh
docker compose config --services     # liste des services
docker compose config --images       # images finales (tags résolus)
docker compose config --volumes
docker compose config --profiles
docker compose --profile debug config   # inclure un profil
docker compose config --format json     # sortie JSON (à combiner avec jq)
```

## Gestion des secrets

Dans `movie-api-pg*/.env`, `DB_PASSWORD` est un mot de passe en clair, injecté via
`environment:` dans `docker-compose.yml`. Problème : il est visible par quiconque a
accès au container ou à l'hôte :

```sh
docker compose config                       # affiche DB_PASSWORD en clair
docker inspect dbmoviepg --format='{{.Config.Env}}'
docker compose exec -it db env | grep PASSWORD
```

### secrets Compose

Compose propose un mécanisme `secrets` qui monte la valeur dans un **fichier** du
container (`/run/secrets/<nom>`) au lieu d'une variable d'environnement : elle
n'apparaît donc plus dans `docker inspect`, ni dans `docker compose config`, ni
dans l'environnement du process.

```yaml
services:
  db:
    image: postgres:${DB_TAG:-18}
    environment:
      POSTGRES_PASSWORD_FILE: /run/secrets/db_password   # suffixe _FILE supporte par l'image postgres
      POSTGRES_USER: ${DB_USER:-umovie}
      POSTGRES_DB: ${DB_NAME:-dbmovie}
    secrets:
      - db_password

secrets:
  db_password:
    file: ./secrets/db_password.txt   # contient uniquement le mot de passe, sans retour a la ligne
```

L'image `postgres` (comme beaucoup d'images officielles : mysql, mariadb...) sait
lire directement un fichier via les variables `*_FILE` : pas besoin de script
supplémentaire.

Autre source possible, à partir d'une variable d'environnement déjà présente côté
hôte/CI (pratique pour éviter un fichier sur disque) :
```yaml
secrets:
  db_password:
    environment: DB_PASSWORD   # lit $DB_PASSWORD au lancement de `docker compose up`
```

`./secrets/` doit être ignoré par git :
```sh
# .gitignore
secrets/
```

```sh
docker compose config                                 # ne montre plus le mot de passe
docker compose exec -it db cat /run/secrets/db_password
docker inspect dbmoviepg --format='{{.Config.Env}}'   # POSTGRES_PASSWORD absent, seul *_FILE apparait
```

⚠️ Avec `docker compose` seul (hors Swarm), le fichier secret est simplement
bind-mounté en lecture seule dans le container : il n'est pas chiffré au repos ni
en transit. Ça évite surtout la fuite par variable d'environnement (logs, `inspect`,
process listing). Pour un vrai chiffrement des secrets, il faut `docker swarm` /
`docker secret create`, ou un outil externe (Vault, SOPS, secrets manager du cloud).

## Gestion des volumes
```sh
docker volume ls 
docker compose down 
docker volume rm movie-api-pg_datadb 
docker compose up -d   # recreer volume

docker compose down -v # remove volume external included
```

## System
```sh
docker system df  # global
docker system df -v # composant par composant (container, image, volume, network)

docker system prune
docker system prune -a
docker system prune -a --volumes
```

## Composition modulable
```sh
docker compose -p moviepgtest --env-file .env-test config
docker compose -p moviepgtest --env-file .env-test up -d 
docker compose -p moviepgtest --env-file .env-test ps

docker compose -p moviepgprod --env-file .env-prod config
docker compose -p moviepgprod --env-file .env-prod up -d 
docker compose -p moviepgprod --env-file .env-prod ps


docker run -it --rm --network movietestnetpg curlimages/curl -X POST api:8080/movies/ -H "Content-Type: application/json" -d '{"title":"Dune: Part Three","year":2026,"duration":150,"director_id":898288}'
docker run -it --rm --network movietestnetpg  curlimages/curl api:8080/movies/30825739

docker run -it --rm --network movieprodnetpg curlimages/curl -X POST api:8080/movies/ -H "Content-Type: application/json" -d …
docker run -it --rm --network movieprodnetpg  curlimages/curl api:8080/movies/30825739
```

### Gerer les options de compose avec des variables d'environnement

- test
```sh
export COMPOSE_PROJECT_NAME=moviepgtest
export COMPOSE_ENV_FILES=.env-test
docker compose config
docker compose build api
docker compose up -d
docker compose ps
docker compose exec -it db bash
```

```sh
$env:COMPOSE_PROJECT_NAME="moviepgtest"
$env:COMPOSE_ENV_FILES=".env-test"
docker compose config
docker compose build api
docker compose up -d
docker compose ps
docker compose exec -it db bash
```

-- prod 
```sh
export COMPOSE_PROJECT_NAME="moviepgprod"
export COMPOSE_ENV_FILES=".env-prod"
docker compose config
docker compose build api
docker compose up -d
docker compose ps
docker compose exec -it db bash



```sh
$env:COMPOSE_PROJECT_NAME="moviepgprod"
$env:COMPOSE_ENV_FILES=".env-prod"
docker compose config
docker compose build api
docker compose up -d
docker compose ps
docker exec -it db bash
```

## Multi - Files
```sh
$env:COMPOSE_PROJECT_NAME="moviepg-tu"
$env:COMPOSE_FILE="docker-compose.yml"  # only compose sans .override
docker compose up -d
```

```sh
$env:COMPOSE_PROJECT_NAME="moviepg-ti"
docker compose up -d    # default : compose + compose.override
```

## MAriaDB vs PostgreSQL
- Postgresql
```sh
$env:COMPOSE_PROJECT_NAME="moviepgstack"
$env:COMPOSE_FILE="docker-compose.api.yml;docker-compose.postgres.yml"
$env:COMPOSE_ENV_FILES=".env,.env.postgres"
# $env:COMPOSE_PROFILES="dbadmin"   # profile dbadmin not activated
docker compose config
docker compose up -d
docker compose ps

docker run -it --rm --network moviepgstack_default curlimages/curl -X POST api:8080/movies/ -H "Content-Type: application/json" -d '{"title":"Dune: Part Three","year":2026,"duration":150,"director_id":898288}'
docker run -it --rm --network moviepgstack_default  curlimages/curl api:8080/movies/30825739
docker compose exec -it db psql -U umovie -d dbmovie -c "select id, title, year from movie where year = 2026"
```

- MariaDB
```sh
$env:COMPOSE_PROJECT_NAME="moviemariastack"
$env:COMPOSE_FILE="docker-compose.api.yml;docker-compose.mariadb.yml"
$env:COMPOSE_ENV_FILES=".env,.env.mariadb"
$env:COMPOSE_PROFILES="dbadmin"
docker compose config
docker compose up -d
docker compose ps

docker run -it --rm --network moviemariastack_default curlimages/curl -X POST api:8080/movies/ -H "Content-Type: application/json" -d '{"title":"Spider-Man: Brand New Day","year":2026,"duration":150}'
docker run -it --rm --network moviemariastack_default curlimages/curl api:8080/movies/8079249
docker compose exec -it db mariadb -u umovie -p dbmovie -c "select id, title, year from movie where year = 2026"
```







































