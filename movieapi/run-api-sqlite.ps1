docker run `
    -e "DB_CREATE_TABLES=true" `
    -p 9999:8080 `
    --name movieapi-sqlite `
    -d movieapi:2.0
