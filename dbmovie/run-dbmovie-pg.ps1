docker run `
    -e POSTGRES_DB=dbmovie `
    -e POSTGRES_USER=umovie `
    -e POSTGRES_PASSWORD=mysecretpassword `
    -v ./sql-init-pg:/docker-entrypoint-initdb.d `
    -p 5999:5432 `
    --name moviedb-pg `
    -d postgres:19
docker ps
docker logs moviedb-pg
docker inspect  -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' moviedb-pg