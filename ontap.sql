CREATE DATABASE f1;
USE f1;
CREATE TABLE teams (
    team_id INT AUTO_INCREMENT PRIMARY KEY,
    team_name VARCHAR(100) NOT NULL,
    hq_country VARCHAR(50) NOT NULL,
    budget_cap DECIMAL(15,2) NOT NULL,
    current_rank INT DEFAULT 0
);

CREATE TABLE drivers (
    driver_id INT AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    driver_number INT NOT NULL UNIQUE,
    nationality VARCHAR(50) NOT NULL,
    annual_salary DECIMAL(12,2) NOT NULL,
    team_id INT,
    FOREIGN KEY (team_id) REFERENCES teams(team_id) ON DELETE SET NULL
);

CREATE TABLE constructors_championship (
    championship_id INT AUTO_INCREMENT PRIMARY KEY,
    season_year YEAR NOT NULL,
    team_id INT,
    total_points DECIMAL(5,1) DEFAULT 0.0,
    FOREIGN KEY (team_id) REFERENCES teams(team_id) ON DELETE CASCADE
);

CREATE TABLE races (
    race_id INT AUTO_INCREMENT PRIMARY KEY,
    race_name VARCHAR(100) NOT NULL,
    circuit_name VARCHAR(100) NOT NULL,
    race_date DATETIME NOT NULL,
    race_status VARCHAR(30) DEFAULT 'Scheduled'
);

CREATE TABLE race_results (
    result_id INT AUTO_INCREMENT PRIMARY KEY,
    driver_id INT,
    race_id INT,
    grid_position INT NOT NULL,
    finish_position INT,
    points_earned DECIMAL(4,1) DEFAULT 0.0,
    fastest_lap_speed DECIMAL(5,2) DEFAULT 0.00,
    FOREIGN KEY (driver_id) REFERENCES drivers(driver_id) ON DELETE CASCADE,
    FOREIGN KEY (race_id) REFERENCES races(race_id) ON DELETE CASCADE
);

INSERT INTO teams (team_name, hq_country, budget_cap, current_rank) 
VALUES 
    ('Red Bull Racing', 'Austria', 135000000.00, 1),
    ('Mercedes', 'Germany', 135000000.00, 2),
    ('Ferrari', 'Italy', 135000000.00, 3),
    ('McLaren', 'UK', 135000000.00, 4),
    ('Aston Martin', 'UK', 135000000.00, 5);

INSERT INTO drivers (full_name, driver_number, nationality, annual_salary, team_id) 
VALUES 
    ('Max Verstappen', 1, 'Dutch', 55000000.00, 1),
    ('Lewis Hamilton', 44, 'British', 45000000.00, 2),
    ('Charles Leclerc', 16, 'Monacan', 34000000.00, 3),
    ('Lando Norris', 4, 'British', 20000000.00, 4),
    ('Fernando Alonso', 14, 'Spanish', 18000000.00, 5);

INSERT INTO constructors_championship (season_year, team_id, total_points) 
VALUES 
    (2024, 1, 860.0),
    (2024, 2, 409.0),
    (2024, 3, 406.0),
    (2024, 4, 302.0),
    (2024, 5, 280.0);

INSERT INTO races (race_name, circuit_name, race_date, race_status) 
VALUES 
    ('Bahrain GP', 'Bahrain International Circuit', '2024-03-02 15:00:00', 'Finished'),
    ('Monaco GP', 'Circuit de Monaco', '2024-05-26 14:00:00', 'Finished'),
    ('Silverstone GP', 'Silverstone Circuit', '2024-07-07 15:00:00', 'Finished'),
    ('Suzuka GP', 'Suzuka International Racing Course', '2024-04-07 14:00:00', 'Finished'),
    ('Monza GP', 'Autodromo Nazionale Monza', '2024-09-01 15:00:00', 'Scheduled');

INSERT INTO race_results (driver_id, race_id, grid_position, finish_position, points_earned, fastest_lap_speed) 
VALUES 
    (1, 1, 1, 1, 25.0, 242.50),
    (2, 1, 3, 2, 18.0, 238.15),
    (3, 1, 2, 3, 15.0, 239.00),
    (4, 1, 5, 4, 12.0, 236.45),
    (5, 1, 4, 21, 0.0, 210.00);
    
UPDATE drivers 
SET annual_salary = annual_salary * 1.1
WHERE nationality = 'British'
AND driver_id IN ( 
SELECT driver_id 
FROM race_results 
GROUP BY driver_id 
HAVING AVG(points_earned) > 15.0);
DELETE FROM race_results
WHERE finish_position > 20;
SELECT 
    d.full_name, 
    t.team_name, 
    SUM(r.points_earned) AS total_points, 
    MAX(r.fastest_lap_speed) AS max_speed
FROM drivers d
JOIN teams t ON d.team_id = t.team_id
JOIN race_results r ON d.driver_id = r.driver_id
GROUP BY d.driver_id, d.full_name, t.team_name;
SELECT 
    t.team_name, 
    SUM(r.points_earned) AS team_total_points
FROM teams t
JOIN drivers d ON t.team_id = d.team_id
JOIN race_results r ON d.driver_id = r.driver_id
GROUP BY t.team_id, t.team_name
HAVING SUM(r.points_earned) > 50;
SELECT driver_id, full_name, annual_salary
FROM drivers
WHERE annual_salary = (SELECT MAX(annual_salary) FROM drivers);
CREATE INDEX idx_driver_perf ON race_results(finish_position, points_earned);
CREATE VIEW view_team_financials AS
SELECT 
    t.team_name, 
    COUNT(d.driver_id) AS total_drivers, 
    SUM(d.annual_salary) AS total_salary_fund
FROM teams t
JOIN drivers d ON t.team_id = d.team_id
WHERE d.annual_salary > 0
GROUP BY t.team_id, t.team_name;


DELIMITER //
CREATE TRIGGER trigger_after_race_results
AFTER INSERT ON race_results
FOR EACH ROW
BEGIN
    IF NEW.points_earned > 25 THEN
	UPDATE drivers
	SET annual_salary = annual_salary + 50000
	WHERE driver_id = NEW.driver_id;
    END IF;
END //
DELIMITER ;
DELIMITER //
CREATE TRIGGER trigger_after_races
AFTER UPDATE ON races
FOR EACH ROW
BEGIN
    DECLARE v_team_id INT;
    IF NEW.race_status = 'Finished' AND OLD.race_status != 'Finished' THEN
	SELECT d.team_id INTO v_team_id
	FROM race_results r
	JOIN drivers d ON r.driver_id = d.driver_id
	WHERE r.race_id = NEW.race_id AND r.finish_position = 1;
	IF v_team_id IS NOT NULL THEN
		UPDATE constructors_championship
		SET total_points = total_points + 10
		WHERE team_id = v_team_id;
	END IF;
	END IF;
END //
DELIMITER ;

DELIMITER //
CREATE PROCEDURE proc_evaluate_driver(IN p_driver_id INT)
BEGIN
    DECLARE v_total_points DECIMAL(10,1);
    SELECT SUM(points_earned) INTO v_total_points
    FROM race_results
    WHERE driver_id = p_driver_id;
    IF v_total_points > 100 THEN
        SELECT 'World Champion Class' AS evaluation;
    ELSEIF v_total_points >= 50 AND v_total_points <= 100 THEN
        SELECT 'Podium Contender' AS evaluation;
    ELSE
        SELECT 'Midfield Driver' AS evaluation;
    END IF;
END //

CREATE PROCEDURE proc_transfer_driver(
    IN p_driver_id INT, 
    IN p_new_team_id INT
)
BEGIN
    DECLARE v_old_team_id INT;
    DECLARE v_new_salary_fund DECIMAL(15,2);
    DECLARE v_team_budget DECIMAL(15,2);

    CREATE TABLE IF NOT EXISTS driver_transfer_history (
        log_id INT AUTO_INCREMENT PRIMARY KEY,
        driver_id INT,
        old_team_id INT,
        new_team_id INT,
        transfer_date DATETIME
    );
    START TRANSACTION;
    SELECT team_id INTO v_old_team_id
    FROM drivers
    WHERE driver_id = p_driver_id;

    UPDATE drivers
    SET team_id = p_new_team_id
    WHERE driver_id = p_driver_id;

    INSERT INTO driver_transfer_history(driver_id, old_team_id, new_team_id, transfer_date)
    VALUES (p_driver_id, v_old_team_id, p_new_team_id, NOW());

    SELECT SUM(annual_salary) INTO v_new_salary_fund
    FROM drivers
    WHERE team_id = p_new_team_id;

    SELECT budget_cap INTO v_team_budget
    FROM teams
    WHERE team_id = p_new_team_id;
    IF v_new_salary_fund > v_team_budget THEN
        ROLLBACK;
    ELSE
        COMMIT;
    END IF;

END //
DELIMITER ;
