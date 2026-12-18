# API Movie

Technologie fastapi sur python.

L'application est paramétrable via 2 variable d'environnement:
- DB_URL (url sqlalchemy de la base)
- DB_CREATE_TABLES  (false, true)

Les dépendances de l'api sont dans le fichier requirements.txt

Pour démarrer l'application faire :
```sh
uvicorn movieapi.main:app --host 0.0.0.0 --port 8080
```

## Build Images
```sh
cd movieapi
docker build -t movieapi:1.0 api-v1.0
docker build -t movieapi:2.0 api-v2.0
```

```sh
docker run `
    -e "DB_CREATE_TABLES=true" `
    -p 9999:8080 `
    --name movieapi-sqlite `
    -d movieapi:2.0
```

```sh
docker run `
    -e "DB_URL=postgresql+psycopg2://umovie:mysecretpassword@172.17.0.2:5432/dbmovie" `
    -p 9999:8080 `
    --name movieapi-pg `
    -d movieapi:2.0
```
