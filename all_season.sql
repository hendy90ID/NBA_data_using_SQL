-- understanding basic of the data ((LINE 69))

DESCRIBE all_season;
ALTER TABLE all_season RENAME COLUMN MyUnknownColumn TO id;

-- data setting and cleaning

UPDATE all_season
SET 
	player_name = NULLIF(TRIM(player_name), ""),
    team_abbreviation = NULLIF(TRIM(team_abbreviation), ""),
    college = NULLIF(TRIM(college), ""),
    country = TRIM(country),
	draft_year = CAST(NULLIF(TRIM(draft_year), "Undrafted") AS UNSIGNED),
    draft_round = CAST(NULLIF(TRIM(draft_round), "Undrafted") AS UNSIGNED),
    draft_number = CAST(NULLIF(TRIM(draft_number), "Undrafted") AS UNSIGNED),
    season = CAST(LEFT(TRIM(season), 4) AS UNSIGNED);
    
ALTER TABLE all_season
MODIFY COLUMN draft_year YEAR,
MODIFY COLUMN draft_round INT,
MODIFY COLUMN draft_number INT,
MODIFY COLUMN season YEAR;

UPDATE all_season
SET
	oreb_pct = ROUND(oreb_pct, 3),
	dreb_pct = ROUND(dreb_pct, 3),
    usg_pct = ROUND(usg_pct, 3),
    ts_pct = ROUND(ts_pct, 3),
    ast_pct = ROUND(ast_pct, 3);
    
UPDATE all_season
SET player_height = ROUND(player_height,3), player_weight = ROUND(player_weight,3);
		
ALTER TABLE all_season
RENAME COLUMN gp TO games_played,
RENAME COLUMN pts TO points_per_game,
RENAME COLUMN reb TO rebound,
RENAME COLUMN ast TO assist,
RENAME COLUMN oreb_pct TO offensive_rebound_pct,
RENAME COLUMN dreb_pct TO defensive_rebound_pct,
RENAME COLUMN usg_pct TO usage_pct,
RENAME COLUMN ts_pct TO true_shooting_pct,
RENAME COLUMN ast_pct TO assist_pct;
	
SELECT * FROM all_season;

SELECT COUNT(DISTINCT(player_name)) FROM all_season;

-- data setting completed

-- cleaning duplicates

WITH all_season1 AS (
	SELECT *, 
		ROW_NUMBER() OVER(PARTITION BY 
		id, player_name, team_abbreviation, age, player_height, player_weight, college, country, draft_year, draft_round, draft_number,
		games_played, points_per_game, rebound, assist, net_rating, offensive_rebound_pct, defensive_rebound_pct, usage_pct, 
		true_shooting_pct, assist_pct, season) AS row_num FROM all_season
)
SELECT * FROM all_season1 WHERE row_num > 1;
# no duplicates

-- checking outlier

SELECT
	MAX(offensive_rebound_pct) max_obp, MIN(offensive_rebound_pct) min_obp, 
    MAX(defensive_rebound_pct) max_drp, MIN(defensive_rebound_pct) min_drp, 
    MAX(usage_pct) max_up, MIN(usage_pct) min_up, 
    MAX(true_shooting_pct) max_tsp, MIN(true_shooting_pct) min_tsp, AVG(true_shooting_pct) avg_tsp,
    MAX(assist_pct) max_ap, MIN(assist_pct) min_ap,
    MAX(net_rating) max_nr, MIN(net_rating) min_nr, AVG(net_rating) avg_nr
FROM all_season;
# true_shooting_pct has outliers, need to be changed to average value

SELECT 
    COUNT(net_rating) AS total_data,
    MIN(net_rating) AS nilai_min,
    MAX(net_rating) AS nilai_max,
    AVG(net_rating) AS rata_rata,
    STDDEV(net_rating) AS standar_deviasi,
    VARIANCE(net_rating) AS varians
FROM all_season;
# net_rating is way above deviations thus setting limit to -15 to +15

SELECT COUNT(net_rating) FROM all_season WHERE net_rating < -15 OR net_rating > 15;
# player not within bracket needs to be adjusted to average value

-- outlier handlings

-- 1. create temporary table of outliers

CREATE TEMPORARY TABLE pwo AS
	SELECT DISTINCT(player_name) FROM all_season
    WHERE
		true_shooting_pct > 1 OR
        net_rating > 15 OR
        net_rating < -15;

-- 2. calculating average value of outliers as base values for outlier values

CREATE TEMPORARY TABLE pwo_avg AS
	SELECT 
		a_s.player_name, 
		AVG(CASE WHEN net_rating BETWEEN -15 AND 15 THEN net_rating END) AS avg_net_rating,
        AVG(CASE WHEN true_shooting_pct <= 1 THEN true_shooting_pct END) AS avg_ts_pct
	FROM all_season AS a_s
    JOIN pwo ON a_s.player_name = pwo.player_name GROUP BY player_name;

-- 3. updating all_season table with average value from outlier table

UPDATE all_season a_s
LEFT JOIN pwo_avg ON a_s.player_name = pwo_avg.player_name
SET
	a_s.net_rating = 
		CASE WHEN a_s.net_rating > 15 OR a_s.net_rating < -15 THEN pwo_avg.avg_net_rating
			ELSE a_s.net_rating END,
	a_s.true_shooting_pct = 
		CASE WHEN a_s.true_shooting_pct > 1 THEN pwo_avg.avg_ts_pct
			ELSE a_s.true_shooting_pct END;
            
-- done with replacing values of outliers and data is considered clean

-- 4. checking for results
            
SELECT player_name, net_rating, true_shooting_pct FROM all_season
WHERE net_rating BETWEEN -15 AND 15 OR true_shooting_pct > 1;

DROP TEMPORARY TABLE pwo;
DROP TEMPORARY TABLE pwo_avg;

-- all data is done processing and clean !!!

-- exploring data

SELECT MIN(season), MAX(season), (MAX(season)-MIN(season)) AS total_season FROM all_season;
# In this NBA data, total 26 seasons from 1996 to 2022

SELECT COUNT(DISTINCT(player_name)) FROM all_season;
# There are 2.551 players associated in NBA through season

SELECT COUNT(DISTINCT(team_abbreviation)) FROM all_season;
# There are 36 teams participated in NBA through season

SELECT COUNT(DISTINCT(country)) FROM all_season;
# There are 82 countries participated in NBA through season

SELECT 
	college, 
    COUNT(DISTINCT(player_name)) AS total_player,
    COUNT(DISTINCT(player_name))/(SELECT COUNT(DISTINCT(player_name)) FROM all_season) * 100 AS percentage
FROM all_season GROUP BY 1 ORDER BY 2 DESC LIMIT 5;
# Turned out 14.15% (361) players are not from college. Kentucky college was producing the most NBA players.

SELECT
	country,
    COUNT(DISTINCT(player_name)) AS total_players,
    COUNT(DISTINCT(player_name))/(SELECT COUNT(DISTINCT(player_name)) FROM all_season) * 100 AS percentage
FROM all_season GROUP BY 1 ORDER BY 2 DESC LIMIT 5;
# Majority NBA players are USA with 83.89% out of total.

/* Questions to Answer
1. Which players lead their seasons in scoring, rebounding, and playmaking - and how efficient are they?

2. How do players from different eras (1990s, 2000s, 2010s, 2020s) compare in size, style, and performance?

3. Which teams, positions, or player types consistently produce top performers?

4. Based on the data, who deserves the MVP crown - and how does your pick compare to the official NBA MVP?
*/	

-- Ranking by points

WITH pts_ranking AS (
	SELECT season,
		RANK() OVER (PARTITION BY season ORDER BY points_per_game DESC) AS pts_ranking_per_season,
		player_name,
		points_per_game
	FROM all_season)
SELECT * FROM pts_ranking WHERE pts_ranking_per_season < 6 ORDER BY season;

-- ranking by rebounds

WITH rbd_ranking AS (
	SELECT season,
		RANK() OVER (PARTITION BY season ORDER BY rebound DESC) AS rbd_ranking_per_season,
		player_name,
		rebound
	FROM all_season)
SELECT * FROM rbd_ranking WHERE rbd_ranking_per_season < 6 ORDER BY season;

-- ranking by assist_per_game

WITH ast_ranking AS (
	SELECT season,
		RANK() OVER (PARTITION BY season ORDER BY assist DESC) AS ast_ranking_per_season,
		player_name,
		assist
	FROM all_season)
SELECT * FROM ast_ranking    
WHERE ast_ranking_per_season < 6
ORDER BY season;

-- 	Compare efficiency stats (TS% vs usage%) - do volume scorers sacrifice efficiency?

SELECT player_name, AVG(true_shooting_pct) AS avg_ts_pct, AVG(usage_pct) AS avg_usage_pct
FROM all_season GROUP BY player_name
ORDER BY 2 DESC, 3 DESC;

/* 
Era & Team Comparisons
- Compare average player size (height/weight) between 1990s, 2000s, 2010s, and 2020s.
- Identify which teams consistently produce top-performing players.
- Look at rookies vs veterans - how do their contributions differ?
*/

-- compare average player size (height/weight) between 1990s, 2000s, 2010s, and 2020s

SELECT
	CONCAT(FLOOR(season / 10) * 10, "s") AS era,
	ROUND(AVG(player_height), 3) AS avg_height,
    ROUND(AVG(player_weight), 3) AS avg_weight
FROM all_season GROUP BY 1;
    
-- determine its performance despite decreasing in height and weight    
    
SELECT
	CONCAT(FLOOR(season / 10) * 10, "s") AS era,
	ROUND(AVG(points_per_game), 3) AS avg_pts,
    ROUND(AVG(rebound), 3) AS avg_rbd,
    ROUND(AVG(assist), 3) AS avg_ast,
    ROUND(AVG(offensive_rebound_pct), 3) AS avg_orbd,
    ROUND(AVG(defensive_rebound_pct), 3) AS avg_drbd,
    ROUND(AVG(net_rating), 3) AS avg_net_rating,
    ROUND(AVG(usage_pct), 3) AS avg_us_pct,
	ROUND(AVG(true_shooting_pct), 3) AS avg_ts_pct,
    ROUND(AVG(assist_pct), 3) AS avg_ast_pct    
FROM all_season GROUP BY era;
# as height and weight are decereasing in 2020s, performances are increasing each year, indicating height and weight towards performance are not relevant

-- Identify which teams consistently produce top-performing players.

DROP VIEW IF EXISTS seasonal_performance_ranking;

CREATE VIEW seasonal_performance_ranking AS(
	SELECT
		season,
		player_name,
        team_abbreviation AS team,
		points_per_game,
		rebound,
		assist,
		net_rating,
		offensive_rebound_pct,
		defensive_rebound_pct,
		usage_pct,
		true_shooting_pct,
		assist_pct,
		RANK() OVER (PARTITION BY season ORDER BY points_per_game DESC) AS pts_ranking,
		RANK() OVER (PARTITION BY season ORDER BY rebound DESC) AS reb_ranking,
		RANK() OVER (PARTITION BY season ORDER BY assist DESC) AS ast_ranking,
		RANK() OVER (PARTITION BY season ORDER BY net_rating DESC) AS net_rating_ranking,
        RANK() OVER (PARTITION BY season ORDER BY offensive_rebound_pct DESC) AS oreb_ranking,
        RANK() OVER (PARTITION BY season ORDER BY defensive_rebound_pct DESC) AS dreb_ranking,
        RANK() OVER (PARTITION BY season ORDER BY usage_pct DESC) AS us_pct_ranking,
        RANK() OVER (PARTITION BY season ORDER BY true_shooting_pct DESC) AS ts_pct_ranking,
        RANK() OVER (PARTITION BY season ORDER BY assist_pct DESC) AS ast_pct_ranking
	FROM 
		all_season
);

SELECT * FROM seasonal_performance_ranking LIMIT 10;

-- identify teams producing the top players with points_per_game_for each season

SELECT season, team, player_name, points_per_game, pts_ranking FROM seasonal_performance_ranking 
WHERE pts_ranking < 6 ORDER BY 1 ASC, 5 ASC;

-- identify teams producing the top players with rebound each season

SELECT season, team, player_name, rebound, reb_ranking FROM seasonal_performance_ranking 
WHERE reb_ranking < 6 ORDER BY 1 ASC, 5 ASC;

-- identify teams producing the top players with assist each season

SELECT season, team, player_name, assist, ast_ranking FROM seasonal_performance_ranking 
WHERE ast_ranking < 6 ORDER BY 1 ASC, 5 ASC;

-- identify teams producing the top players with net_rating each season

SELECT season, team, player_name, net_rating, net_rating_ranking FROM seasonal_performance_ranking 
WHERE net_rating_ranking < 6 ORDER BY 1 ASC, 5 ASC;

-- Look at rookies vs veterans - how do their contributions differ?

-- create backup table

CREATE TABLE all_season1 AS (
	SELECT *
	FROM all_season
);

-- adding experience level of rookie and veteran. Rookie has the same season year as debut year

ALTER TABLE all_season ADD experience_level VARCHAR(50);

UPDATE all_season
SET experience_level = CASE WHEN draft_year = season THEN 'Rookie' ELSE 'Veteran' END;

SELECT * FROM all_season LIMIT 10;

SELECT experience_level,
	ROUND(AVG(points_per_game),3) AS avg_pts,
    ROUND(AVG(rebound),3) AS avg_reb,
    ROUND(AVG(assist),3) AS avg_ast,
    ROUND(AVG(net_rating),3) AS avg_net_rating,
    ROUND(AVG(offensive_rebound_pct),3) AS avg_oreb_pct,
    ROUND(AVG(defensive_rebound_pct),3) AS avg_dreb_pct,
    ROUND(AVG(usage_pct),3) AS avg_usg_pct,
    ROUND(AVG(true_shooting_pct),3) AS avg_ts_pct,
    ROUND(AVG(assist_pct),3) AS avg_ast_pct
FROM all_season GROUP BY 1;
# Veteran have more contributions in all aspects as experiences goes along

-- drill down to eras of 1990s, 2000s, 2010s, 2020s

SELECT 
	CONCAT(FLOOR(season/10)*10,'s') AS era,
	experience_level,
	ROUND(AVG(points_per_game),3) AS avg_pts,
    ROUND(AVG(rebound),3) AS avg_reb,
    ROUND(AVG(assist),3) AS avg_ast,
    ROUND(AVG(net_rating),3) AS avg_net_rating,
    ROUND(AVG(offensive_rebound_pct),3) AS avg_oreb_pct,
    ROUND(AVG(defensive_rebound_pct),3) AS avg_dreb_pct,
    ROUND(AVG(usage_pct),3) AS avg_usg_pct,
    ROUND(AVG(true_shooting_pct),3) AS avg_ts_pct,
    ROUND(AVG(assist_pct),3) AS avg_ast_pct
FROM all_season GROUP BY 1, 2 ORDER BY 1,2;
# in every era, veterans consistently performed better than rookies

-- attempt to create MVP list

-- based on NBA rules, MVP Score = (PPG * TS% * 2) + APG + RPG

CREATE VIEW MVP_ranking_by_season AS (
	SELECT player_name, season, MVP_score, RANK() OVER (PARTITION BY season ORDER BY MVP_score DESC) AS MVP_rank
    FROM (
		SELECT player_name, season,
			ROUND(((points_per_game * true_shooting_pct * 2) + assist + rebound),2) AS MVP_score
		FROM all_season
    ) AS MVP_rankings
);

SELECT * FROM MVP_ranking_by_season WHERE MVP_rank = 1 ORDER BY 2 ASC;

-- comparing data with official data released by NBA

SELECT * FROM nba_finals_mvps_1996_2022;

SELECT msr.season, msr.player_name, ofm.Official_MVP as official_MVP
FROM MVP_seasonal_rankings AS msr
JOIN nba_finals_mvps_1996_2022 AS ofm ON msr.season = ofm.Season
WHERE msr.MVP_rank = 1;
# the list matched in 1996 with Michael Jordan as MVP and in 2011 with LeBron James. 
# This is affected by another rules stated players need to have 65 games beforehand before eligible in MVP rankings.

SELECT COUNT(DISTINCT player_name) AS unique_winners
FROM MVP_ranking_by_season WHERE MVP_rank = 1;    
# there has been 12 winners holding MVP throughout seasons from 1996 to 2022

SELECT player_name, COUNT(*) AS MVP_titles FROM MVP_ranking_by_season
WHERE MVP_rank = 1 GROUP BY 1 ORDER BY 2 DESC;
# Lebron James holds the most MVP titles with 8 MVPs throughout seasons from 1996 to 2022 