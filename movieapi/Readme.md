# API Movie

Technologie fastapi sur python.

L'application est paramétrable via 2 variable d'environnement:
- DB_URL (url sqlalchemy de la base)
- ENV DB_CREATE_TABLES  (false, true)

Les dépendances de l'api sont dans le fichier requirements.txt

Pour démarrer l'application faire :
```sh
uvicorn movieapi.main:app --host 0.0.0.0 --port 8080
```
