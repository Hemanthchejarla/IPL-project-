-- Objective Questions
-- 1.List the different dtypes of columns in table “ball_by_ball” (using information schema)
SELECT
  COLUMN_NAME,
  DATA_TYPE
FROM
  INFORMATION_SCHEMA.COLUMNS
WHERE
  TABLE_SCHEMA = 'ipl'
  AND TABLE_NAME = 'Ball_by_Ball';
-- 2. What is the total number of runs scored in 1st season by RCB (bonus: also include the extra runs using the extra runs table) 
SELECT
    'Season 1' AS Season_Name,
    (
        SELECT
            COALESCE(SUM(b.Runs_Scored), 0)
        FROM
            Ball_by_Ball b
        JOIN
            Matches m ON b.Match_Id = m.Match_Id
        WHERE
            m.Season_Id = 6        -- Season 1
            AND b.Team_Batting = 2 -- RCB
    )
    +
    (
        SELECT
            COALESCE(SUM(er.Extra_Runs), 0)
        FROM
            Extra_Runs er
        WHERE
            (er.Match_Id, er.Innings_No) IN (
                SELECT DISTINCT
                    b.Match_Id,
                    b.Innings_No
                FROM
                    Ball_by_Ball b
                JOIN
                    Matches m ON b.Match_Id = m.Match_Id
                WHERE
                    m.Season_Id = 6
                    AND b.Team_Batting = 2
            )
    ) AS Total_Runs_Scored_by_RCB;

-- 3. How many players were more than the age of 25 during season 2014?
SELECT
  COUNT(DISTINCT p.Player_Id) AS Player_Count_Over_25
FROM
  Player AS p
  JOIN Player_Match AS pm ON p.Player_Id = pm.Player_Id
  JOIN Matches AS m ON pm.Match_Id = m.Match_Id
  JOIN Season AS s ON m.Season_Id = s.Season_Id
WHERE
  s.Season_Year = 2014
  AND (
    2014 - YEAR(p.DOB)
  ) > 25;
-- 4. How many matches did RCB win in 2013?
SELECT
  COUNT(Match_Id) AS RCB_Wins_2013
FROM
  Matches
WHERE
  Season_Id = 6 -- Corresponds to Season_Year 2013
  AND Match_Winner = 2; -- Corresponds to RCB
-- 5. List the top 10 players according to their strike rate in the last 4 seasons
WITH
  Balls_Faced AS (
    -- Count all balls faced by a striker, excluding wides
    SELECT
      b.Striker,
      COUNT(b.Ball_Id) AS Total_Balls
    FROM
      Ball_by_Ball AS b
      JOIN Matches AS m ON b.Match_Id = m.Match_Id
    WHERE
      m.Season_Id IN (6, 7, 8, 9) -- 2013, 2014, 2015, 2016
      AND NOT EXISTS (
        SELECT
          1
        FROM
          Extra_Runs AS er
        WHERE
          er.Match_Id = b.Match_Id
          AND er.Over_Id = b.Over_Id
          AND er.Ball_Id = b.Ball_Id
          AND er.Innings_No = b.Innings_No
          AND er.Extra_Type_Id = 3 -- Assuming 3 is 'wides'
      )
    GROUP BY
      b.Striker
  ),
  Runs_Scored AS (
    -- Count all runs scored by a striker
    SELECT
      b.Striker,
      SUM(b.Runs_Scored) AS Total_Runs
    FROM
      Ball_by_Ball AS b
      JOIN Matches AS m ON b.Match_Id = m.Match_Id
    WHERE
      m.Season_Id IN (6, 7, 8, 9)
    GROUP BY
      b.Striker
  )
SELECT
  p.Player_Name,
  rs.Total_Runs,
  bf.Total_Balls,
  (rs.Total_Runs * 100.0 / bf.Total_Balls) AS Strike_Rate
FROM
  Runs_Scored AS rs
  JOIN Balls_Faced AS bf ON rs.Striker = bf.Striker
  JOIN Player AS p ON rs.Striker = p.Player_Id
WHERE
  bf.Total_Balls > 100 -- Set a minimum of 100 balls faced
ORDER BY
  Strike_Rate DESC
LIMIT
  10;
-- 6. What are the average runs scored by each batsman considering all the seasons?
WITH
  Batsman_Runs AS (
    SELECT
      Striker,
      SUM(Runs_Scored) AS Total_Runs
    FROM
      Ball_by_Ball
    GROUP BY
      Striker
  ),
  Batsman_Outs AS (
    SELECT
      Player_Out,
      COUNT(Match_Id) AS Total_Outs
    FROM
      Wicket_Taken
    GROUP BY
      Player_Out
  )
SELECT
  p.Player_Name,
  br.Total_Runs,
  bo.Total_Outs,
  (br.Total_Runs * 1.0 / bo.Total_Outs) AS Batting_Average
FROM
  Batsman_Runs AS br
  JOIN Batsman_Outs AS bo ON br.Striker = bo.Player_Out
  JOIN Player AS p ON br.Striker = p.Player_Id
WHERE
  bo.Total_Outs > 0 -- Avoid division by zero
ORDER BY
  Batting_Average DESC;
-- 7. What are the average wickets taken by each bowler considering all the seasons?
WITH
-- Total runs scored by each batsman
Batsman_Runs AS (
    SELECT
        Striker,
        SUM(Runs_Scored) AS Total_Runs
    FROM
        Ball_by_Ball
    GROUP BY
        Striker
),

-- Total number of times each batsman got out
Batsman_Outs AS (
    SELECT
        Player_Out,
        COUNT(Match_Id) AS Total_Outs
    FROM
        Wicket_Taken
    GROUP BY
        Player_Out
)

SELECT
    p.Player_Name,
    br.Total_Runs,
    bo.Total_Outs,
    (br.Total_Runs * 1.0 / bo.Total_Outs) AS Batting_Average
FROM
    Batsman_Runs AS br
JOIN
    Batsman_Outs AS bo ON br.Striker = bo.Player_Out
JOIN
    Player AS p ON br.Striker = p.Player_Id
WHERE
    bo.Total_Outs > 0
ORDER BY
    Batting_Average DESC
LIMIT 10;

-- 8. List all the players who have average runs scored greater than the overall average and who have taken wickets greater than the overall average
-- Note: Assumes 'Out_Id = 7' is 'run out'.
WITH
  Batsman_Runs AS (
    SELECT
      Striker,
      SUM(Runs_Scored) AS Total_Runs
    FROM
      Ball_by_Ball
    GROUP BY
      Striker
  ),
  Batsman_Outs AS (
    SELECT
      Player_Out,
      COUNT(Match_Id) AS Total_Outs
    FROM
      Wicket_Taken
    GROUP BY
      Player_Out
  ),
  Batting_Avg AS (
    SELECT
      p.Player_Id,
      p.Player_Name,
      (br.Total_Runs * 1.0 / bo.Total_Outs) AS Ind_Batting_Average
    FROM
      Batsman_Runs AS br
      JOIN Batsman_Outs AS bo ON br.Striker = bo.Player_Out
      JOIN Player AS p ON br.Striker = p.Player_Id
    WHERE
      bo.Total_Outs > 20 -- Min 20 dismissals for stable avg
  ),
  Bowler_Wickets AS (
    SELECT
      b.Bowler,
      COUNT(wt.Player_Out) AS Total_Wickets
    FROM
      Wicket_Taken AS wt
      JOIN Ball_by_Ball AS b ON wt.Match_Id = b.Match_Id
      AND wt.Over_Id = b.Over_Id
      AND wt.Ball_Id = b.Ball_Id
      AND wt.Innings_No = b.Innings_No
    WHERE
      wt.Kind_Out != 7
    GROUP BY
      b.Bowler
  ),
  Bowler_Matches AS (
    SELECT
      Player_Id,
      COUNT(DISTINCT Match_Id) AS Matches_Played
    FROM
      Player_Match
    GROUP BY
      Player_Id
  ),
  Bowling_Avg AS (
    SELECT
      p.Player_Id,
      p.Player_Name,
      (
        bw.Total_Wickets * 1.0 / bm.Matches_Played
      ) AS Ind_Wickets_Average
    FROM
      Bowler_Wickets AS bw
      JOIN Bowler_Matches AS bm ON bw.Bowler = bm.Player_Id
      JOIN Player AS p ON bw.Bowler = p.Player_Id
    WHERE
      bm.Matches_Played > 20 -- Min 20 matches played
  ),
  Overall_Averages AS (
    SELECT
      (
        SELECT
          SUM(Total_Runs) * 1.0 / SUM(Total_Outs)
        FROM
          Batsman_Runs
          JOIN Batsman_Outs ON Striker = Player_Out
      ) AS Overall_Batting_Avg,
      (
        SELECT
          SUM(Total_Wickets) * 1.0 / SUM(Matches_Played)
        FROM
          Bowler_Wickets
          JOIN Bowler_Matches ON Bowler = Player_Id
      ) AS Overall_Wickets_Avg
  )
SELECT
  ba.Player_Name
FROM
  Batting_Avg AS ba
  JOIN Bowling_Avg AS boa ON ba.Player_Id = boa.Player_Id
  CROSS JOIN Overall_Averages AS oa
WHERE
  ba.Ind_Batting_Average > oa.Overall_Batting_Avg
  AND boa.Ind_Wickets_Average > oa.Overall_Wickets_Avg;
-- 9. Create a table rcb_record table that shows the wins and losses of RCB in an individual venue.
CREATE TABLE rcb_record AS (
  SELECT
    v.Venue_Name,
    SUM(
      CASE
        WHEN m.Match_Winner = 2 THEN 1
        ELSE 0
      END
    ) AS Wins,
    SUM(
      CASE
        WHEN m.Match_Winner != 2
        AND m.Outcome_type = 1 THEN 1 -- Outcome 1 = 'Result'
        ELSE 0
      END
    ) AS Losses
  FROM
    Matches AS m
    JOIN Venue AS v ON m.Venue_Id = v.Venue_Id
  WHERE
    m.Team_1 = 2
    OR m.Team_2 = 2 -- RCB is Team_Id 2
  GROUP BY
    v.Venue_Name
);
-- 10. What is the impact of bowling style on wickets taken?
-- Note: Assumes 'Out_Id = 7' is 'run out'.
SELECT
  bs.Bowling_skill,
  COUNT(wt.Player_Out) AS Total_Wickets
FROM
  Wicket_Taken AS wt
  JOIN Ball_by_Ball AS b ON wt.Match_Id = b.Match_Id
  AND wt.Over_Id = b.Over_Id
  AND wt.Ball_Id = b.Ball_Id
  AND wt.Innings_No = b.Innings_No
  JOIN Player AS p ON b.Bowler = p.Player_Id
  JOIN Bowling_Style AS bs ON p.Bowling_skill = bs.Bowling_Id
WHERE
  wt.Kind_Out != 7 -- Exclude run-outs
GROUP BY
  bs.Bowling_skill
ORDER BY
  Total_Wickets DESC;
-- 11.	Write the SQL query to provide a status of whether the performance of the team is better than the previous year's performance on the basis of the number of runs scored by the team in the season and the number of wickets taken
-- Note: Assumes 'Out_Id = 7' is 'run out'.
WITH
  RCB_Batting_Innings AS (
    SELECT DISTINCT
      b.Match_Id,
      b.Innings_No,
      s.Season_Year
    FROM
      Ball_by_Ball AS b
      JOIN Matches AS m ON b.Match_Id = m.Match_Id
      JOIN Season AS s ON m.Season_Id = s.Season_Id
    WHERE
      b.Team_Batting = 2 -- RCB
  ),
  Season_Runs AS (
    SELECT
      s.Season_Year,
      SUM(b.Runs_Scored) + (
        SELECT
          SUM(er.Extra_Runs)
        FROM
          Extra_Runs AS er
          JOIN RCB_Batting_Innings AS rbi ON er.Match_Id = rbi.Match_Id
          AND er.Innings_No = rbi.Innings_No
        WHERE
          rbi.Season_Year = s.Season_Year
      ) AS Total_Runs_Scored
    FROM
      Ball_by_Ball AS b
      JOIN Matches AS m ON b.Match_Id = m.Match_Id
      JOIN Season AS s ON m.Season_Id = s.Season_Id
    WHERE
      b.Team_Batting = 2
    GROUP BY
      s.Season_Year
  ),
  Season_Wickets AS (
    SELECT
      s.Season_Year,
      COUNT(wt.Player_Out) AS Total_Wickets_Taken
    FROM
      Wicket_Taken AS wt
      JOIN Ball_by_Ball AS b ON wt.Match_Id = b.Match_Id
      AND wt.Over_Id = b.Over_Id
      AND wt.Ball_Id = b.Ball_Id
      AND wt.Innings_No = b.Innings_No
      JOIN Matches AS m ON b.Match_Id = m.Match_Id
      JOIN Season AS s ON m.Season_Id = s.Season_Id
    WHERE
      b.Team_Bowling = 2 -- RCB Bowling
      AND wt.Kind_Out != 7 -- Exclude run-outs
    GROUP BY
      s.Season_Year
  ),
  Combined_Stats AS (
    SELECT
      sr.Season_Year,
      sr.Total_Runs_Scored,
      sw.Total_Wickets_Taken,
      LAG(sr.Total_Runs_Scored, 1, 0) OVER (
        ORDER BY
          sr.Season_Year
      ) AS Prev_Year_Runs,
      LAG(sw.Total_Wickets_Taken, 1, 0) OVER (
        ORDER BY
          sr.Season_Year
      ) AS Prev_Year_Wickets
    FROM
      Season_Runs AS sr
      JOIN Season_Wickets AS sw ON sr.Season_Year = sw.Season_Year
  )
SELECT
  Season_Year,
  Total_Runs_Scored,
  Prev_Year_Runs,
  Total_Wickets_Taken,
  Prev_Year_Wickets,
  CASE
    WHEN Total_Runs_Scored > Prev_Year_Runs
    AND Total_Wickets_Taken > Prev_Year_Wickets THEN 'Better than last year'
    WHEN Total_Runs_Scored < Prev_Year_Runs
    AND Total_Wickets_Taken < Prev_Year_Wickets THEN 'Worse than last year'
    ELSE 'Mixed Performance'
  END AS Performance_Status
FROM
  Combined_Stats
WHERE
  Prev_Year_Runs > 0;
-- 13. Using SQL, write a query to find out the average wickets taken by each bowler in each venue. Also, rank the gender according to the average value.
-- Note: Assumes 'Out_Id = 7' is 'run out'.
WITH
  Wickets_Per_Venue AS (
    SELECT
      b.Bowler,
      m.Venue_Id,
      COUNT(wt.Player_Out) AS Total_Wickets
    FROM
      Wicket_Taken AS wt
      JOIN Ball_by_Ball AS b ON wt.Match_Id = b.Match_Id
      AND wt.Over_Id = b.Over_Id
      AND wt.Ball_Id = b.Ball_Id
      AND wt.Innings_No = b.Innings_No
      JOIN Matches AS m ON b.Match_Id = m.Match_Id
    WHERE
      wt.Kind_Out != 7 -- Exclude run-outs
    GROUP BY
      b.Bowler,
      m.Venue_Id
  ),
  Matches_Per_Venue AS (
    SELECT
      pm.Player_Id,
      m.Venue_Id,
      COUNT(DISTINCT m.Match_Id) AS Total_Matches
    FROM
      Player_Match AS pm
      JOIN Matches AS m ON pm.Match_Id = m.Match_Id
    GROUP BY
      pm.Player_Id,
      m.Venue_Id
  ),
  Avg_Wickets_Per_Venue AS (
    SELECT
      wpv.Bowler,
      v.Venue_Name,
      (
        wpv.Total_Wickets * 1.0 / mpv.Total_Matches
      ) AS Avg_Wickets
    FROM
      Wickets_Per_Venue AS wpv
      JOIN Matches_Per_Venue AS mpv ON wpv.Bowler = mpv.Player_Id
      AND wpv.Venue_Id = mpv.Venue_Id
      JOIN Venue AS v ON wpv.Venue_Id = v.Venue_Id
    WHERE
      mpv.Total_Matches > 2 -- Min 3 matches at the venue for a stable average
  )
SELECT
  p.Player_Name,
  awv.Venue_Name,
  awv.Avg_Wickets,
  RANK() OVER (
    PARTITION BY
      awv.Venue_Name
    ORDER BY
      awv.Avg_Wickets DESC
  ) AS Rank_in_Venue
FROM
  Avg_Wickets_Per_Venue AS awv
  JOIN Player AS p ON awv.Bowler = p.Player_Id;
-- 14. Which of the given players have consistently performed well in past seasons?
WITH
  Player_Scores_Per_Match AS (
    -- Get score for every match a player batted
    SELECT
      Striker,
      Match_Id,
      SUM(Runs_Scored) AS Match_Score
    FROM
      Ball_by_Ball
    GROUP BY
      Striker,
      Match_Id
  ),
  Player_Season_Stats AS (
    -- Calculate average and consistency (standard deviation)
    SELECT
      p.Player_Name,
      AVG(psm.Match_Score) AS Average_Score,
      STDDEV_SAMP(psm.Match_Score) AS Score_StdDev,
      COUNT(psm.Match_Id) AS Innings_Batted
    FROM
      Player_Scores_Per_Match AS psm
      JOIN Player AS p ON psm.Striker = p.Player_Id
    GROUP BY
      p.Player_Name
  )
SELECT
  Player_Name,
  Average_Score,
  Score_StdDev,
  Innings_Batted
FROM
  Player_Season_Stats
WHERE
  Innings_Batted > 20 -- Min 20 innings
  AND Average_Score > 25 -- High average
  AND Score_StdDev < 20 -- Low standard deviation (high consistency)
ORDER BY
  Average_Score DESC,
  Score_StdDev ASC;
-- 15. Are there players who are better suited to specific venues or conditions?

WITH
-- Runs scored by each player per match
Player_Scores_Per_Match AS (
    SELECT
        Striker,
        Match_Id,
        SUM(Runs_Scored) AS Match_Score
    FROM
        Ball_by_Ball
    GROUP BY
        Striker, Match_Id
),

-- Average and consistency calculation
Player_Season_Stats AS (
    SELECT
        p.Player_Name,
        AVG(psm.Match_Score) AS Average_Score,
        STDDEV_SAMP(psm.Match_Score) AS Score_StdDev,
        COUNT(psm.Match_Id) AS Innings_Batted
    FROM
        Player_Scores_Per_Match psm
    JOIN
        Player p ON psm.Striker = p.Player_Id
    GROUP BY
        p.Player_Name
)

SELECT
    Player_Name,
    Average_Score,
    Score_StdDev,
    Innings_Batted
FROM
    Player_Season_Stats
WHERE
    Innings_Batted > 20
    AND Average_Score > 25
    AND Score_StdDev < 20
ORDER BY
    Average_Score DESC,
    Score_StdDev ASC;



-- Subjective Questions

-- 1. How does the toss decision affect the result of the match?
-- Overall Toss Impact:
SELECT
    CASE
        WHEN Toss_Winner = Match_Winner THEN 'Toss Winner Won Match'
        ELSE 'Toss Winner Lost Match'
    END AS Toss_Impact,
    COUNT(*) AS Match_Count
FROM matches
GROUP BY Toss_Impact;
-- 🔹 Toss Impact Percentage
SELECT
    ROUND(
        SUM(CASE WHEN Toss_Winner = Match_Winner THEN 1 ELSE 0 END) * 100.0
        / COUNT(*),
        2
    ) AS Toss_Win_Percentage
FROM matches;
-- Venue-wise Toss Impact-- 
SELECT
    v.Venue_Name,
    ROUND(
        SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) * 100.0
        / COUNT(*),
        2
    ) AS Toss_Win_Percentage
FROM matches m
JOIN venue v
    ON m.Venue_Id = v.Venue_Id
GROUP BY v.Venue_Name
ORDER BY Toss_Win_Percentage DESC;

-- 3.	What are some of the parameters that should be focused on while selecting the players?
-- Death Over Strike Rate
SELECT
    p.Player_Name,
    COUNT(*) AS Balls_Faced_Death,
    SUM(b.Runs_Scored) AS Runs_in_Death,
    ROUND((SUM(b.Runs_Scored) * 100.0) / COUNT(*), 2) AS Death_Over_SR
FROM
    Ball_by_Ball b
JOIN
    Player p
    ON b.Striker = p.Player_Id
WHERE
    b.Over_Id BETWEEN 16 AND 20
GROUP BY
    p.Player_Name
HAVING
    Balls_Faced_Death >= 10
ORDER BY
    Death_Over_SR DESC;
-- 4.	Which players offer versatility in their skills and can contribute effectively with both bat and ball? (can you visualize the data for the same)
WITH Batting AS (
    SELECT
        b.Striker AS Player_Id,
        p.Player_Name,
        SUM(b.Runs_Scored) AS Total_Runs
    FROM ball_by_ball b
    JOIN player p
        ON b.Striker = p.Player_Id
    GROUP BY b.Striker, p.Player_Name
),

Bowling AS (
    SELECT
        b.Bowler AS Player_Id,
        COUNT(*) AS Total_Wickets
    FROM ball_by_ball b
    JOIN wicket_taken w
        ON b.Match_Id = w.Match_Id
       AND b.Over_Id = w.Over_Id
       AND b.Ball_Id = w.Ball_Id
       AND b.Innings_No = w.Innings_No
    WHERE
        w.Kind_Out != 7   -- Exclude run-outs
    GROUP BY b.Bowler
)

SELECT
    bt.Player_Name,
    bt.Total_Runs,
    bw.Total_Wickets
FROM Batting bt
JOIN Bowling bw
    ON bt.Player_Id = bw.Player_Id
WHERE
    bt.Total_Runs > 300
    AND bw.Total_Wickets >= 5
ORDER BY
    bt.Total_Runs DESC,
    bw.Total_Wickets DESC;

-- 5. Are there players whose presence positively influences the morale and performance of the team? (justify your answer using visualization)
-- Players with Highest Man of the Match Awards
SELECT
    p.Player_Name,
    COUNT(*) AS Man_of_Match_Count
FROM matches m
JOIN player p
    ON m.Man_of_the_Match = p.Player_Id
GROUP BY p.Player_Name
ORDER BY Man_of_Match_Count DESC
LIMIT 10;
-- 2. Man of the Match in Winning Matches (High-Impact Players
SELECT
    p.Player_Name,
    COUNT(*) AS MOM_in_Wins
FROM matches m
JOIN player p
    ON m.Man_of_the_Match = p.Player_Id
WHERE m.Match_Winner IS NOT NULL
GROUP BY p.Player_Name
ORDER BY MOM_in_Wins DESC;
-- 3. Consistency Across Seasons:
SELECT
    s.Season_Year,
    p.Player_Name,
    COUNT(*) AS MOM_Count
FROM matches m
JOIN season s ON m.Season_Id = s.Season_Id
JOIN player p ON m.Man_of_the_Match = p.Player_Id
GROUP BY s.Season_Year, p.Player_Name
ORDER BY s.Season_Year, MOM_Count DESC;

-- 6. What would you suggest to RCB before going to the mega auction?
-- 1 Squad Composition of RCB
WITH Batting_Stats AS (
    SELECT
        b.Striker AS Player_Id,
        SUM(b.Runs_Scored) AS Total_Runs
    FROM ball_by_ball b
    GROUP BY b.Striker
),
Bowling_Stats AS (
    SELECT
        w.Player_Out AS Player_Id,
        COUNT(*) AS Total_Wickets
    FROM wicket_taken w
    WHERE w.Kind_Out != 7
    GROUP BY w.Player_Out
),
Player_Stats AS (
    SELECT
        p.Player_Id,
        p.Player_Name,
        COUNT(DISTINCT pm.Match_Id) AS Matches_Played,
        COALESCE(bs.Total_Runs, 0) AS Total_Runs,
        COALESCE(bw.Total_Wickets, 0) AS Total_Wickets
    FROM player p
    JOIN player_match pm ON p.Player_Id = pm.Player_Id
    LEFT JOIN Batting_Stats bs ON p.Player_Id = bs.Player_Id
    LEFT JOIN Bowling_Stats bw ON p.Player_Id = bw.Player_Id
    WHERE pm.Team_Id = 2   -- RCB
    GROUP BY p.Player_Id, p.Player_Name
)
SELECT
    CASE
        WHEN Total_Runs > 500 AND Total_Wickets > 25 THEN 'All-Rounder'
        WHEN Total_Runs > 800 THEN 'Batter'
        WHEN Total_Wickets > 40 THEN 'Bowler'
        ELSE 'Support Player'
    END AS Player_Role,
    COUNT(*) AS Player_Count
FROM Player_Stats
WHERE Matches_Played >= 10
GROUP BY Player_Role;
 -- 2 Death Over Bowling Performance
WITH Death_Over_Economy AS (
    SELECT
        b.Team_Bowling AS Team_Id,
        ROUND(SUM(b.Runs_Scored) / (COUNT(*) / 6.0), 2) AS Death_Economy
    FROM ball_by_ball b
    WHERE b.Over_Id BETWEEN 16 AND 20
    GROUP BY b.Team_Bowling
)
SELECT
    t.Team_Name,
    doe.Death_Economy
FROM Death_Over_Economy doe
JOIN team t ON doe.Team_Id = t.Team_Id
ORDER BY doe.Death_Economy;
-- 3 All-Rounder Availability Check
WITH Batting_Stats AS (
    SELECT
        b.Striker AS Player_Id,
        SUM(b.Runs_Scored) AS Total_Runs
    FROM ball_by_ball b
    GROUP BY b.Striker
),

Bowling_Stats AS (
    SELECT
        w.Player_Out AS Player_Id,
        COUNT(*) AS Total_Wickets
    FROM wicket_taken w
    WHERE w.Kind_Out != 7   -- exclude run-outs
    GROUP BY w.Player_Out
),

RCB_Players AS (
    SELECT DISTINCT
        pm.Player_Id
    FROM player_match pm
    WHERE pm.Team_Id = 2   -- RCB
)

SELECT
    p.Player_Name,
    COALESCE(bs.Total_Runs, 0) AS Total_Runs,
    COALESCE(bw.Total_Wickets, 0) AS Total_Wickets
FROM RCB_Players rp
JOIN player p
    ON rp.Player_Id = p.Player_Id
LEFT JOIN Batting_Stats bs
    ON rp.Player_Id = bs.Player_Id
LEFT JOIN Bowling_Stats bw
    ON rp.Player_Id = bw.Player_Id
WHERE
    COALESCE(bs.Total_Runs, 0) > 300
    AND COALESCE(bw.Total_Wickets, 0) > 20
ORDER BY
    Total_Runs DESC,
    Total_Wickets DESC;

-- 7.	What do you think could be the factors contributing to the high-scoring matches and the impact on viewership and team strategies.
-- Average Runs per Match by Season
SELECT
    s.Season_Year,
    ROUND(SUM(b.Runs_Scored) / COUNT(DISTINCT b.Match_Id), 2) AS Avg_Runs_Per_Match
FROM ball_by_ball b
JOIN matches m ON b.Match_Id = m.Match_Id
JOIN season s ON m.Season_Id = s.Season_Id
GROUP BY s.Season_Year
ORDER BY s.Season_Year;
-- 8. Analyze the impact of home-ground advantage on team performance and identify strategies to maximize this advantage for RCB.
-- Note: Assumes RCB's (Team_Id 2) home ground is Venue_Id 1 (M. Chinnaswamy)
-- 1. RCB Home vs Away Performance
SELECT
    CASE
        WHEN v.Venue_Name = 'M Chinnaswamy Stadium' THEN 'Home'
        ELSE 'Away'
    END AS Match_Type,
    COUNT(*) AS Matches_Played,
    SUM(CASE WHEN m.Match_Winner = 2 THEN 1 ELSE 0 END) AS Matches_Won
FROM matches m
JOIN venue v
    ON m.Venue_Id = v.Venue_Id
WHERE m.Team_1 = 2 OR m.Team_2 = 2   -- RCB
GROUP BY Match_Type;
-- 2. Win Percentage – Home vs Away
SELECT
    Match_Type,
    ROUND(Matches_Won * 100.0 / Matches_Played, 2) AS Win_Percentage
FROM (
    SELECT
        CASE
            WHEN v.Venue_Name = 'M Chinnaswamy Stadium' THEN 'Home'
            ELSE 'Away'
        END AS Match_Type,
        COUNT(*) AS Matches_Played,
        SUM(CASE WHEN m.Match_Winner = 2 THEN 1 ELSE 0 END) AS Matches_Won
    FROM matches m
    JOIN venue v ON m.Venue_Id = v.Venue_Id
    WHERE m.Team_1 = 2 OR m.Team_2 = 2
    GROUP BY Match_Type
) t;
-- 3. Average Runs at Home Ground
SELECT
    v.Venue_Name,
    ROUND(SUM(b.Runs_Scored) / COUNT(DISTINCT b.Match_Id), 2) AS Avg_Runs_Per_Match
FROM ball_by_ball b
JOIN matches m ON b.Match_Id = m.Match_Id
JOIN venue v ON m.Venue_Id = v.Venue_Id
WHERE v.Venue_Name = 'M Chinnaswamy Stadium'
GROUP BY v.Venue_Name;
-- 9.Come up with a visual and analytical analysis of the RCB's past season's performance and potential reasons for them not winning a trophy.
-- 1. Season-wise Performance Analysis
-- 🔹 SQL – Matches Played vs Wins per Season
SELECT
    s.Season_Year,
    COUNT(*) AS Matches_Played,
    SUM(CASE WHEN m.Match_Winner = 2 THEN 1 ELSE 0 END) AS Matches_Won
FROM matches m
JOIN season s ON m.Season_Id = s.Season_Id
WHERE m.Team_1 = 2 OR m.Team_2 = 2   -- RCB
GROUP BY s.Season_Year
ORDER BY s.Season_Year;
-- 2. League Stage vs Knockout Performance
-- 🔹 SQL – Knockout Match Performance
SELECT
    s.Season_Year,
    m.Match_Id,
    CASE
        WHEN m.Match_Winner = 2 THEN 'Won Final'
        ELSE 'Lost Final'
    END AS Final_Result
FROM matches m
JOIN season s ON m.Season_Id = s.Season_Id
WHERE m.Match_Id IN (
    SELECT MAX(Match_Id)
    FROM matches
    GROUP BY Season_Id
);
-- 3. Home vs Away Performance Impact
-- 🔹 SQL – Home vs Away Wins
SELECT
    CASE
        WHEN v.Venue_Name = 'M Chinnaswamy Stadium' THEN 'Home'
        ELSE 'Away'
    END AS Match_Type,
    COUNT(*) AS Matches,
    SUM(CASE WHEN m.Match_Winner = 2 THEN 1 ELSE 0 END) AS Wins
FROM matches m
JOIN venue v ON m.Venue_Id = v.Venue_Id
WHERE m.Team_1 = 2 OR m.Team_2 = 2
GROUP BY Match_Type;
-- 11.	In the "Match" table, some entries in the "Opponent_Team" column are incorrectly spelled as "Delhi_Capitals" instead of "Delhi_Daredevils". Write an SQL query to replace all occurrences of "Delhi_Capitals" with "Delhi_Daredevils".
UPDATE Match
SET Opponent_Team = 'Delhi_Daredevils'
WHERE Opponent_Team = 'Delhi_Capitals';


-- 