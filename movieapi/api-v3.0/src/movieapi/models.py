from sqlalchemy import Column, Integer, String, Date, ForeignKey
from sqlalchemy.orm import relationship
from .database import Base

class Movie(Base):
    __tablename__ = "movie"

    id = Column(Integer, primary_key=True, index=True)
    title = Column(String, index=True)
    year = Column(Integer)
    duration = Column(Integer, nullable=True)  # Duration in minutes
    director_id = Column(Integer, ForeignKey("person.id"), nullable=True)

    director = relationship("Person", back_populates="movies_directed")

class Person(Base):
    __tablename__ = "person"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String, index=True)
    birthdate = Column(Date, nullable=True)

    movies_directed = relationship("Movie", back_populates="director")
