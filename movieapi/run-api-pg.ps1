docker run `
    -e "DB_URL=postgresql+psycopg2://umovie:mysecretpassword@172.17.0.2:5432/dbmovie" `
    -p 9998:8080 `
    --name movieapi-pg `
    -d movieapi:2.0
