docker run `
    -e "DB_URL=mariadb+pymysql://umovie:mysecretpassword@172.17.0.3:3306/dbmovie" `
    -p 9997:8080 `
    --name movieapi-maria `
    -d movieapi:2.0
