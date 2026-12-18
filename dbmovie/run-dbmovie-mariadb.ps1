docker run `
    -e MARIADB_DATABASE=dbmovie `
    -e MARIADB_USER=umovie `
    -e MARIADB_USER_PASSWORD=mysecretpassword `
    -e MARIADB_ROOT_PASSWORD=mysupersecretpassword `
    -v ./sql-init-maria-mysql:/docker-entrypoint-initdb.d `
    -p 5998:3306 `
    --name moviedb-maria `
    -d mariadb:13.1
docker ps
docker logs moviedb-maria
docker inspect  -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' moviedb-maria