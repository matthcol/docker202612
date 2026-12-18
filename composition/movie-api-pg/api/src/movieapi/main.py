import os

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from .database import Base, engine
from .routers import movies, persons, probe

app = FastAPI()

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# Créer les tables si demandé explicitement (prototypage / sqlite)
if os.environ.get("DB_CREATE_TABLES", "false").lower() == "true":
    Base.metadata.create_all(bind=engine)

app.include_router(movies.router)
app.include_router(persons.router)
app.include_router(probe.router)
