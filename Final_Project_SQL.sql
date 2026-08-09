CREATE DATABASE Customers_transactions;

UPDATE customers SET Gender = NULL WHERE Gender = '';
UPDATE customers SET Age = NULL WHERE Age = '';
ALTER TABLE customers MODIFY Age INT NULL;

SELECT * FROM transactions;

CREATE TABLE transactions
(date_new DATE,
id_check INT,
ID_client INT,
Count_products DECIMAL(10,3),
Sum_payment DECIMAL(10,2));

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\transactions.csv"
INTO TABLE Transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SHOW VARIABLES LIKE 'secure_file_priv';

##. Клиенты с непрерывной историей + метрики
WITH monthly_activity AS(
	SELECT
		ID_client,
        DATE_FORMAT(date_new, '%y-%m') AS ym
	FROM transactions
    WHERE date_new >= '2015-06-01'
    AND date_new < '2016-06-01'
    GROUP BY ID_client, ym
),
active_clients AS(
	SELECT ID_client
    FROM monthly_activity
    GROUP BY ID_client
    HAVING COUNT(DISTINCT ym) = 12
)
SELECT
	t.ID_client,
    AVG(t.Sum_payment) AS avg_check,
    SUM(t.Sum_payment) / 12 AS avg_monthly_spend,
    COUNT(*) AS total_transactions
FROM transactions t
JOIN active_clients ac
	ON t.ID_client = ac.ID_client
WHERE t.date_new >= '2015-06-01'
AND t.date_new < '2016-06-01'
GROUP BY t.ID_client;

##2. Метрики по месяцам
SELECT
	DATE_FORMAT(date_new, '%Y-%m') AS ym,
	AVG(Sum_payment) AS avg_check,
    COUNT(*) / COUNT(DISTINCT ID_client) AS avg_operations_per_client,
    COUNT(DISTINCT ID_client) AS clients_count,
    COUNT(*) AS total_operations,
    SUM(Sum_payment) AS total_amount
FROM transactions
WHERE date_new >= '2015-06-01'
AND date_new < '2016-06-01'
GROUP BY ym;

##3. Доля операций и выручки по месяцам
WITH yearly AS (
	SELECT
		COUNT(*) AS total_ops,
        SUM(Sum_payment) AS total_amount
	FROM transactions
    WHERE date_new >= '2015-06-01'
    AND date_new < '2016-06-01'
)
SELECT
	DATE_FORMAT(t.date_new, '%y-%m') AS ym,
    COUNT(*) / MAX(y.total_ops) AS ops_share,
    SUM(t.Sum_payment) / MAX(y.total_amount) AS amount_share
FROM transactions t
JOIN yearly y
WHERE t.date_new >= '2015-06-01'
AND t.date_new < '2016-06-01'
GROUP BY ym;

##% M / F / NA + доля затрат
SELECT
	DATE_FORMAT(t.date_new, '%y-%m') AS ym,
    c.Gender,
    COUNT(DISTINCT t.ID_client) * 1.0
		/ SUM(COUNT(DISTINCT t.ID_client)) OVER (PARTITION BY DATE_FORMAT(t.date_new, '%y-%m')) AS gender_ratio,
	SUM(t.Sum_payment) * 1.0
		/ SUM(SUM(t.Sum_payment)) OVER(PARTITION BY DATE_FORMAT(t.date_new, '%y-%m')) AS spend_ratio
FROM transactions t
LEFT JOIN customers c
	ON t.ID_client = c.ID_client
WHERE t.date_new >= '2015-06-01'
AND t.date_new < '2016-06-01'
GROUP BY ym, c.Gender;

##5. Возрастные группы (шаг 10 лет)
WITH age_groups AS(
	SELECT
		Id_client,
        CASE
			WHEN Age IS NULL THEN 'NA'
            ELSE CONCAT(FLOOR(Age/10) * 10, '-', FLOOR(Age/10) * 10 + 9)
		END AS age_group
	FROM customers
)
SELECT
	ag.age_group,
    COUNT(t.Id_check) AS total_transactions,
    SUM(t.Sum_payment) AS total_amount
FROM transactions t
JOIN age_groups ag
	ON t.ID_client = ag.Id_client
WHERE t.date_new >= '2015-06-01'
AND t.date_new < '2016-06-01'
GROUP BY ag.age_group;

##6. Поквартально + средние + %
WITH base AS (
	SELECT
		t.*,
		CASE
			WHEN c.Age IS NULL THEN 'NA'
			ELSE CONCAT(FLOOR(c.Age/10) * 10, '-', FLOOR(c.Age/10) * 10 + 9)
		END AS age_group,
		CONCAT(YEAR(t.date_new), '-Q', QUARTER(t.date_new)) AS quarterr
	FROM transactions t
    LEFT JOIN customers c
		ON t.ID_client = c.Id_client
	WHERE t.date_new >= '2015-06-01'
    AND t.date_new < '2016-06-01'
)
SELECT
	age_group,
    quarterr,
    AVG(Sum_payment) AS avg_check,
    COUNT(*) AS transactions,
    SUM(Sum_payment) AS total_amount,
    SUM(Sum_payment) * 1.0
		/ SUM(SUM(Sum_payment)) OVER (PARTITION BY quarterr) AS percent_share
FROM base
GROUP BY age_group, quarterr;