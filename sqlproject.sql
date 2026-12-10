CREATE TABLE movies (
  adult BOOLEAN, budget NUMERIC, genres TEXT,
  id INT PRIMARY KEY,
  original_language TEXT, original_title TEXT, overview TEXT,
  popularity NUMERIC, production_companies TEXT, production_countries TEXT,
  release_date DATE, revenue NUMERIC, runtime NUMERIC,
  spoken_languages TEXT, status TEXT, tagline TEXT, title TEXT,
  vote_average NUMERIC, vote_count INT, year INT,
  collection TEXT, profit NUMERIC
);

CREATE TABLE links (
  movieId INT PRIMARY KEY,   -- MovieLens id
  imdbId  TEXT,              -- TEXT keeps leading zeros
  tmdbId  INT UNIQUE         -- = movies.id
);

CREATE TABLE ratings (
  userId INT, movieId INT, rating NUMERIC(2,1),
  rated_at TIMESTAMP, rating_year INT,
  PRIMARY KEY (userId, movieId)
);

CREATE TABLE credits (
  id INT PRIMARY KEY, director TEXT, top_cast TEXT, cast_count INT
);

CREATE TABLE keywords (
  id INT PRIMARY KEY, keywords TEXT
);


SELECT 'movies' AS tbl, COUNT(*) FROM movies UNION ALL   -- 45433
SELECT 'links',    COUNT(*) FROM links    UNION ALL      -- 9082
SELECT 'ratings',  COUNT(*) FROM ratings  UNION ALL      -- 99810
SELECT 'credits',  COUNT(*) FROM credits  UNION ALL      -- 45432
SELECT 'keywords', COUNT(*) FROM keywords;               -- 45432


ALTER TABLE links    ADD CONSTRAINT fk_links_movies    FOREIGN KEY (tmdbId)  REFERENCES movies(id);
ALTER TABLE ratings  ADD CONSTRAINT fk_ratings_links   FOREIGN KEY (movieId) REFERENCES links(movieId);
ALTER TABLE credits  ADD CONSTRAINT fk_credits_movies  FOREIGN KEY (id)      REFERENCES movies(id);
ALTER TABLE keywords ADD CONSTRAINT fk_keywords_movies FOREIGN KEY (id)      REFERENCES movies(id);


CREATE VIEW movie_ratings AS
SELECT r.userId, r.rating, r.rated_at, r.rating_year,
       m.id AS movie_id, m.title, m.genres, m.year, m.original_language,
       m.budget, m.revenue, m.runtime, m.vote_average, m.vote_count,
       c.director, c.top_cast
FROM ratings r
JOIN links  l ON r.movieId = l.movieId
JOIN movies m ON l.tmdbId  = m.id
LEFT JOIN credits c ON m.id = c.id;

-------------------------------------------------------------------------------------------------------------
--questions and queries

-- Total movies 
SELECT  count(*) FROM movies;

-- 1. Movies released per year
SELECT year, COUNT(*) AS movies FROM movies
WHERE year BETWEEN 1990 AND 2017 GROUP BY year ORDER BY year;



SELECT rating, COUNT(*) AS n,
      ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct
FROM ratings GROUP BY rating ORDER BY rating;

-- 3. Top genres
SELECT g AS genre, COUNT(*) AS movies
FROM movies, UNNEST(STRING_TO_ARRAY(genres,'|')) AS g
GROUP BY g ORDER BY movies DESC LIMIT 10;

-- 4. Ratings overview
SELECT COUNT(*) AS total_ratings, COUNT(DISTINCT userId) AS users,
       COUNT(DISTINCT movieId) AS movies_rated, ROUND(AVG(rating),2) AS avg_rating
FROM ratings;

-- 5. Rating distribution
SELECT rating, COUNT(*) AS n,
       ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct
FROM ratings GROUP BY rating ORDER BY rating;

-- 6. Top 10 movies by average user rating (min 50 ratings)
SELECT title, ROUND(AVG(rating),2) AS avg_rating, COUNT(*) AS n
FROM movie_ratings GROUP BY movie_id, title
HAVING COUNT(*) >= 50 ORDER BY avg_rating DESC, n DESC LIMIT 10;

-- 7. Most-rated movies
SELECT title, COUNT(*) AS n FROM movie_ratings
GROUP BY movie_id, title ORDER BY n DESC LIMIT 10;

-- 8. Most active users
SELECT userId, COUNT(*) AS n, ROUND(AVG(rating),2) AS avg_rating
FROM ratings GROUP BY userId ORDER BY n DESC LIMIT 10;

-- 9. Average rating by genre (min 1000 ratings)
SELECT g AS genre, ROUND(AVG(rating),2) AS avg_rating, COUNT(*) AS n
FROM movie_ratings, UNNEST(STRING_TO_ARRAY(genres,'|')) AS g
GROUP BY g HAVING COUNT(*) >= 1000 ORDER BY avg_rating DESC;

-- 10. Average rating by decade
SELECT (year/10)*10 AS decade, ROUND(AVG(rating),2) AS avg_rating, COUNT(*) AS n
FROM movie_ratings WHERE year IS NOT NULL GROUP BY decade ORDER BY decade;

-- 11. Best directors (min 5 movies and 200 ratings)
SELECT director, ROUND(AVG(rating),2) AS avg_rating,
       COUNT(DISTINCT movie_id) AS movies, COUNT(*) AS n
FROM movie_ratings WHERE director IS NOT NULL
GROUP BY director
HAVING COUNT(DISTINCT movie_id) >= 5 AND COUNT(*) >= 200
ORDER BY avg_rating DESC LIMIT 10;

-- 12. Most profitable movies (known budget of at least 1M)
SELECT title, year, budget, revenue, profit FROM movies
WHERE budget >= 1000000 AND revenue IS NOT NULL
ORDER BY profit DESC LIMIT 10;

-- 13. Movies by original language
SELECT original_language, COUNT(*) FROM movies
GROUP BY original_language ORDER BY 2 DESC LIMIT 10;

-- 14. IMDB-style weighted rating
WITH stats AS (
  SELECT AVG(vote_average) AS c,
         PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY vote_count) AS m
  FROM movies WHERE vote_count > 0)
SELECT mv.title, mv.vote_average, mv.vote_count,
       ROUND(((mv.vote_count/(mv.vote_count+s.m))*mv.vote_average
            + (s.m/(mv.vote_count+s.m))*s.c)::numeric, 2) AS weighted_rating
FROM movies mv, stats s
WHERE mv.vote_count >= s.m ORDER BY weighted_rating DESC LIMIT 10;

-- 15. Ratings per year
SELECT rating_year, COUNT(*) FROM ratings GROUP BY rating_year ORDER BY rating_year;

-- 16. Top collections by revenue
SELECT collection, COUNT(*) AS films, ROUND(SUM(revenue)/1e6) AS revenue_millions
FROM movies WHERE collection IS NOT NULL
GROUP BY collection ORDER BY SUM(revenue) DESC NULLS LAST LIMIT 10;

-- 17. One actor's movies by average rating (change the name)
SELECT title, year, ROUND(AVG(rating),2) AS avg_rating, COUNT(*) AS n
FROM movie_ratings WHERE top_cast ILIKE '%Tom Hanks%'
GROUP BY movie_id, title, year HAVING COUNT(*) >= 20
ORDER BY avg_rating DESC LIMIT 10;

-- 18. Search by keyword
SELECT m.title, k.keywords FROM keywords k JOIN movies m ON m.id = k.id
WHERE k.keywords ILIKE '%time travel%'
ORDER BY m.vote_count DESC NULLS LAST LIMIT 10;

-- 19. Missing values in movies
SELECT COUNT(*) FILTER (WHERE budget IS NULL)       AS no_budget,
       COUNT(*) FILTER (WHERE revenue IS NULL)      AS no_revenue,
       COUNT(*) FILTER (WHERE runtime IS NULL)      AS no_runtime,
       COUNT(*) FILTER (WHERE release_date IS NULL) AS no_date
FROM movies;
