# Docker


```sh
docker ps
docker ps -a

docker run hello-world # name trié au sort, image hello-world:latest

docker image ls

# lifecycle
docker start 80b587d6bf4b
docker start wizardly_northcutt
docker stop wizardly_northcutt
docker restart wizardly_northcutt

# suppresion
docker rm wizardly_northcutt vigorous_taussig

# better run hello-world
docker run --rm hello-world
docker run --rm -it hello-world  # i: interactive, t: output/tty 

docker run --rm -it python:3.15  # commande exécuté python3

docker run -d nginx:1.30-alpine  # d: detach / daemon
docker run --name nginx-proxy -d nginx:1.30-alpine

docker stop nginx-proxy
docker start nginx-proxy
docker restart nginx-proxy

docker rm amazing_einstein # KO if running

# 2 temps
docker stop amazing_einstein
docker rm amazing_einstein

# force mode
docker rm -f sharp_nobel

docker exec -it nginx-proxy bash # KO: alpine n'a pas bash
docker exec -it nginx-proxy sh

docker run --name nginx-proxy2 -d nginx:1.30-trixie
docker exec -it nginx-proxy2 bash
    cat /etc/os-release 
    apt update
    apt install procps psmisc iproute2 curl
    pas -aef
    pstree
    ip a  # 172.17.0.2
    ss -plantu
    curl localhost
docker exec -it nginx-proxy2 cat /etc/os-release

docker pull curlimages/curl:8.23.0
docker run --rm -it curlimages/curl:8.23.0 --version 
docker run --rm -it curlimages/curl:8.23.0 nginx-proxy2 # KO dns
docker run --rm -it curlimages/curl:8.23.0 172.17.0.2

docker network ls
docker network inspect bridge

docker logs nginx-proxy2
docker inspect nginx-proxy2
    # "Networks": {
    #             "bridge": {
    #                 "IPAMConfig": null,
    #                 "Links": null,
    #                 "Aliases": null,
    #                 "MacAddress": "ce:9b:ba:8a:4d:08",
    #                 "DriverOpts": null,
    #                 "GwPriority": 0,
    #                 "NetworkID": "7b6f36a76acabb284f0823f4e074ffb779fdc44aef3b34691ddb23f9193898c1",
    #                 "EndpointID": "662c83aa3b859331d627e9ab75b1dca93b6552e8f1642f40c31428bd81a56416",
    #                 "Gateway": "172.17.0.1",
    #                 "IPAddress": "172.17.0.2",
    #                 "IPPrefixLen": 16,
    #                 "IPv6Gateway": "",
    #                 "GlobalIPv6Address": "",
    #                 "GlobalIPv6PrefixLen": 0,
    #                 "DNSNames": null
    #             }
    #         }
    #     }

docker inspect -f '{{json .NetworkSettings.Networks.bridge.IPAddress}}' nginx-proxy2

docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' nginx-proxy2

docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'

docker image inspect nginx:1.30-trixie

docker rm -f nginx-proxy nginx-proxy2


docker run --name nginx-proxy -p 8080:80 -d nginx:1.30-trixie   
curl localhost:8080
curl 192.168.1.25:8080  # wifi card

docker run --name nginx-proxy -p 127.0.0.1:8080:80 -d nginx:1.30-trixie  

docker pull postgres:19
docker image inspect postgres:19
docker run --name pgdbresto -d postgres:19 # KO: exited
docker run --name pgdbresto -e POSTGRES_PASSWORD=mysecretpassword -p 5999:5432 -d postgres:19
docker logs pgdbresto
# run : docker-entrypoint (checkup + initdb) + cmd (serveur postgres)

 docker inspect pgdbresto # IP: 172.17.0.3

docker stop  pgdbresto
docker start  pgdbresto
docker logs  pgdbresto
# run : docker-entrypoint (checkup => existing db) + cmd (serveur postgres)

docker run --rm -it postgres:19 bash # cmd alternative
    psql -U postgres -h 172.17.0.3 -p 5432 -d postgres

docker run --rm -it postgres:19  psql -U postgres -h 172.17.0.3 -p 5432 -d postgres

 docker run --rm -it python:3.15 bash  # CMD alternative

docker run --rm -it -v ./hello:/scripts python:3.15 bash
    ls /scripts # OK mon script est là
    python /scripts/hello.py

docker run --rm -it -v ./hello:/scripts python:3.15 python /scripts/hello.py

docker build -t pythonhello:1.0 .  
docker run --rm -it pythonhello:1.0 # execute new CMD

docker run --rm -it pythonhello:1.0 bash
```

## Atelier movieapi
```sh
cd movieapi/api-v2.0
docker build -t movieapi:1.0-RC .
docker run -p 8081:8080 --name movieapi -e "DB_CREATE_TABLES=true" -d movieapi:1.0-RC
docker exec -it movieapi bash
```

## base postgres avec tables + data

```sh
docker run \
    --name pgdbmovie \
    -e POSTGRES_DB=dbmovie \
    -e POSTGRES_USER=umovie \
    -e POSTGRES_PASSWORD=mysecretpassword \
    -v ./sql-init:/docker-entrypoint-initdb.d \
    -p 5998:5432 \
    --name moviedb-pg \
    -d postgres:19
```

```pwsh
docker run `
    --name pgdbmovie `
    -e POSTGRES_DB=dbmovie `
    -e POSTGRES_USER=umovie `
    -e POSTGRES_PASSWORD=mysecretpassword `
    -v ./sql-init:/docker-entrypoint-initdb.d `
    -p 5998:5432 `
    --name moviedb-pg `
    -d postgres:19
```

```sh
docker ps
docker logs moviedb-pg
docker stop moviedb-pg
docker start moviedb-pg
docker exec -it moviedb-pg bash 
    psql -U umovie -d dbmovie
docker inspect moviedb-pg  # ip: 172.17.0.2
```
