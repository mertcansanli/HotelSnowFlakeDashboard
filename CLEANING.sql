CREATE OR REPLACE FILE FORMAT FF_CSV
    TYPE=CSV
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    SKIP_HEADER=1
    NULL_IF=('null','NULL','');

--Creating a stage

Create or Replace STAGE STG_HOTEL_BOOKING
    FILE_FORMAT = FF_CSV;
    --ON_ERROR = CONTINUE;
--CREATING BRONZE TABLE LAYOUT

CREATE OR REPLACE TABLE BRONZE_HOTEL_BOOKING(
    booking_id STRING,
    hotel_id STRING,
    hotel_city STRING,
    customer_id STRING,
    customer_name STRING,
    customer_mail STRING,
    check_in_date STRING,
    check_out_date STRING,
    room_type STRING,
    number_guest STRING,
    total_amount STRING,
    currency STRING,
    booking_stats STRING

);

--Loading data from stage

COPY INTO BRONZE_HOTEL_BOOKING
FROM @STG_HOTEL_BOOKING
ON_ERROR=CONTINUE;

--Making Sure That data is copied 
SELECT * 
FROM BRONZE_HOTEL_BOOKING
limit 10;


--Seems about right,time to make our silver table

CREATE OR REPLACE TABLE HOTEL_BOOKING_SILVER(
    booking_id VARCHAR,
    hotel_id VARCHAR,
    hotel_city VARCHAR,
    customer_id VARCHAR,
    customer_name VARCHAR,
    customer_mail VARCHAR,
    customer_check_in_date DATE,
    customer_check_out_date DATE,
    room_type VARCHAR,
    num_guest INTEGER,
    total_amount NUMBER(10,2),
    currency VARCHAR,
    booking_stat VARCHAR
    

);

--Inserting cleaned data to silver layer

INSERT INTO HOTEL_BOOKING_SILVER
SELECT
    booking_id,
    hotel_id,
    INITCAP(TRIM(hotel_city)) as hotel_city,
    customer_id,
    INITCAP(TRIM(customer_name)) as customer_name,
    CASE
        WHEN customer_mail LIKE '%@%.%' then lower(trim(customer_mail))  --nullfying unvalid emails.
        else null
    END as customer_mail,
    TRY_TO_DATE(check_in_date) as customer_check_in_date,
    TRY_TO_DATE(check_out_date) as customer_check_out_date,
    room_type,
    TRY_TO_NUMBER(number_guest) AS num_guest,
    ABS(TRY_TO_NUMBER(total_amount)) AS total_amount,
    currency,
    case
        when lower(booking_stats) in ('confirmed','confirmd','confirmeed','con%') THEN 'Confirmed'
        else INITCAP(booking_stats)
    END as booking_stat
FROM BRONZE_HOTEL_BOOKING
WHERE 
    TRY_TO_DATE(CHECK_IN_DATE) IS NOT NULL
    AND TRY_TO_DATE(CHECK_OUT_DATE) IS NOT NULL
    AND TRY_TO_DATE(check_out_date) >= TRY_TO_DATE(check_in_date);

--GOLD LAYER AGGREGATION 

CREATE OR REPLACE TABLE GOLD_AGG_DAILY_BOOKING AS 
SELECT 
    customer_check_in_date as booking_date,
    count(*) as total_bookings,
    SUM(total_amount) as total_revenue
FROM HOTEL_BOOKING_SILVER
GROUP BY customer_check_in_date;


--Hotel City Sales table

CREATE OR REPLACE TABLE GOLD_AGG_HOTEL_CITY_SALES AS
SELECT
    hotel_city,
    SUM(total_amount) as total_revenue
from HOTEL_BOOKING_SILVER
GROUP BY hotel_city
order by total_revenue DESC;

--CLEAN GOLD LAYER TABLE

CREATE OR REPLACE TABLE HOTEL_BOOKING_GOLD_CLEAN AS
SELECT
    booking_id,
    hotel_id,
    hotel_city,
    customer_id,
    customer_name,
    customer_mail,
    customer_check_in_date,
    customer_check_out_date,
    room_type,
    num_guest,
    total_amount,
    currency,
    booking_stat
FROM HOTEL_BOOKING_SILVER;


SELECT * 
FROM HOTEL_BOOKING_GOLD_CLEAN
LIMIT 10;