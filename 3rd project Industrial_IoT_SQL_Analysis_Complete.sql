/*
PROJECT 3: INDUSTRIAL IoT & PREDICTIVE MAINTENANCE ANALYSIS
SQL analysis script
Database: industrial_iot_analysis
Tool: PostgreSQL

Purpose
-------
This script explores machine performance, maintenance activity and sensor
readings. It is organised as practical analysis questions, with readable
column names and comments explaining what each query is intended to show.
*/


/* 01. Maintenance overview by machine
   Shows which machines have the most maintenance events, cost and downtime. */
SELECT
    machine_id,
    COUNT(*) AS total_maintenance_events,
    ROUND(SUM(maintenance_cost_inr), 2) AS total_maintenance_cost_inr,
    ROUND(SUM(maintenance_downtime_hours), 2) AS total_maintenance_downtime_hours
FROM maintenance
GROUP BY machine_id
ORDER BY total_maintenance_events DESC;


/* 02. Preventive vs corrective maintenance
   Compares event count, total cost and average downtime by maintenance type. */
SELECT
    maintenance_type,
    COUNT(*) AS total_events,
    ROUND(SUM(maintenance_cost_inr), 2) AS total_cost_inr,
    ROUND(AVG(maintenance_downtime_hours), 2) AS average_downtime_hours
FROM maintenance
GROUP BY maintenance_type
ORDER BY total_events DESC;


/* 03. Average sensor readings by machine
   Summarises temperature, vibration and pressure with flagged anomaly counts. */
SELECT
    machine_id,
    ROUND(AVG(temperature_c), 2) AS average_temperature_c,
    ROUND(AVG(vibration_mm_s), 2) AS average_vibration_mm_s,
    ROUND(AVG(pressure_psi), 2) AS average_pressure_psi,
    COUNT(*) FILTER (WHERE LOWER(anomaly_flag) = 'true') AS anomaly_readings
FROM sensor_readings
GROUP BY machine_id
ORDER BY anomaly_readings DESC;


/* 04. Anomaly percentage by machine
   Calculates the share of each machine's readings flagged as anomalies. */
SELECT
    machine_id,
    COUNT(*) AS total_sensor_readings,
    COUNT(*) FILTER (WHERE LOWER(anomaly_flag) = 'true') AS anomaly_readings,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE LOWER(anomaly_flag) = 'true')
        / NULLIF(COUNT(*), 0),
        2
    ) AS anomaly_percentage
FROM sensor_readings
GROUP BY machine_id
ORDER BY anomaly_percentage DESC;


/* 05. Most common maintenance issues
   Ranks issue categories by frequency and shows related cost and downtime. */
SELECT
    issue_category,
    COUNT(*) AS total_occurrences,
    ROUND(SUM(maintenance_cost_inr), 2) AS total_cost_inr,
    ROUND(AVG(maintenance_downtime_hours), 2) AS average_downtime_hours
FROM maintenance
GROUP BY issue_category
ORDER BY total_occurrences DESC;


/* 06. Monthly maintenance trend
   Tracks maintenance events, cost and downtime by calendar month. */
SELECT
    DATE_TRUNC('month', date)::DATE AS maintenance_month,
    COUNT(*) AS total_events,
    ROUND(SUM(maintenance_cost_inr), 2) AS monthly_cost_inr,
    ROUND(SUM(maintenance_downtime_hours), 2) AS monthly_downtime_hours
FROM maintenance
GROUP BY DATE_TRUNC('month', date)
ORDER BY maintenance_month;


/* 07. Machine criticality and maintenance activity
   Keeps every machine in the result, including machines with no events. */
SELECT
    m.machine_id,
    m.machine_name,
    m.criticality,
    COUNT(mt.maintenance_id) AS total_maintenance_events,
    ROUND(COALESCE(SUM(mt.maintenance_cost_inr), 0), 2) AS total_maintenance_cost_inr
FROM machines AS m
LEFT JOIN maintenance AS mt
    ON m.machine_id = mt.machine_id
GROUP BY
    m.machine_id,
    m.machine_name,
    m.criticality
ORDER BY total_maintenance_events DESC, m.machine_id;


/* 08. Machines with repeated sensor anomalies
   Flags machines with more than five anomaly readings for closer review.
   This is a screening query, not a prediction of future failures. */
SELECT
    machine_id,
    COUNT(*) AS total_anomaly_readings,
    ROUND(AVG(temperature_c), 2) AS average_temperature_c,
    ROUND(AVG(vibration_mm_s), 2) AS average_vibration_mm_s
FROM sensor_readings
WHERE LOWER(anomaly_flag) = 'true'
GROUP BY machine_id
HAVING COUNT(*) > 5
ORDER BY total_anomaly_readings DESC;


/* 09. Maintenance cost by issue and maintenance type
   Compares which issue and maintenance-type combinations cost more. */
SELECT
    issue_category,
    maintenance_type,
    COUNT(*) AS total_events,
    ROUND(SUM(maintenance_cost_inr), 2) AS total_cost_inr
FROM maintenance
GROUP BY issue_category, maintenance_type
ORDER BY total_cost_inr DESC;


/* 10. Monthly sensor anomaly trend
   Compares the number of readings with the number flagged as anomalies. */
SELECT
    DATE_TRUNC('month', date)::DATE AS reading_month,
    COUNT(*) AS total_readings,
    COUNT(*) FILTER (WHERE LOWER(anomaly_flag) = 'true') AS total_anomalies
FROM sensor_readings
GROUP BY DATE_TRUNC('month', date)
ORDER BY reading_month;


/* 11. Maintenance events and sensor anomalies by machine
   Summarises each table separately before joining, avoiding duplicated counts. */
WITH maintenance_summary AS (
    SELECT
        machine_id,
        COUNT(*) AS maintenance_events
    FROM maintenance
    GROUP BY machine_id
),
sensor_summary AS (
    SELECT
        machine_id,
        COUNT(*) FILTER (WHERE LOWER(anomaly_flag) = 'true') AS sensor_anomalies
    FROM sensor_readings
    GROUP BY machine_id
)
SELECT
    m.machine_id,
    m.machine_name,
    COALESCE(ms.maintenance_events, 0) AS maintenance_events,
    COALESCE(ss.sensor_anomalies, 0) AS sensor_anomalies
FROM machines AS m
LEFT JOIN maintenance_summary AS ms
    ON m.machine_id = ms.machine_id
LEFT JOIN sensor_summary AS ss
    ON m.machine_id = ss.machine_id
ORDER BY sensor_anomalies DESC, maintenance_events DESC, m.machine_id;


/* 12. Production performance by machine
   Compares planned output with actual output and summarises operating time,
   downtime, defective units and energy use. */
SELECT
    p.machine_id,
    m.machine_name,
    SUM(p.planned_units) AS total_planned_units,
    SUM(p.produced_units) AS total_produced_units,
    ROUND(
        100.0 * SUM(p.produced_units) / NULLIF(SUM(p.planned_units), 0),
        2
    ) AS production_efficiency_percentage,
    ROUND(SUM(p.operating_hours), 2) AS total_operating_hours,
    ROUND(SUM(p.downtime_hours), 2) AS total_downtime_hours,
    SUM(p.defective_units) AS total_defective_units,
    ROUND(
        100.0 * SUM(p.defective_units) / NULLIF(SUM(p.produced_units), 0),
        2
    ) AS defect_rate_percentage,
    ROUND(SUM(p.energy_kwh), 2) AS total_energy_kwh
FROM production AS p
JOIN machines AS m
    ON p.machine_id = m.machine_id
GROUP BY p.machine_id, m.machine_name
ORDER BY total_downtime_hours DESC;


/* 13. Monthly production and downtime trend
   Shows how output and downtime change from month to month. */
SELECT
    DATE_TRUNC('month', date)::DATE AS production_month,
    SUM(planned_units) AS planned_units,
    SUM(produced_units) AS produced_units,
    ROUND(SUM(downtime_hours), 2) AS downtime_hours,
    ROUND(
        100.0 * SUM(produced_units) / NULLIF(SUM(planned_units), 0),
        2
    ) AS production_efficiency_percentage
FROM production
GROUP BY DATE_TRUNC('month', date)
ORDER BY production_month;


/* 14. Machines with the highest defect rates
   Calculates defect rate from total defective units divided by total output.
   The result is ordered by defect rate, with total output shown for context. */
SELECT
    machine_id,
    SUM(produced_units) AS total_produced_units,
    SUM(defective_units) AS total_defective_units,
    ROUND(
        100.0 * SUM(defective_units) / NULLIF(SUM(produced_units), 0),
        2
    ) AS defect_rate_percentage
FROM production
GROUP BY machine_id
ORDER BY defect_rate_percentage DESC;


/* 15. Energy use per produced unit
   Compares energy intensity across machines. A higher value means more
   recorded energy was used per unit produced in this dataset. */
SELECT
    machine_id,
    ROUND(SUM(energy_kwh), 2) AS total_energy_kwh,
    SUM(produced_units) AS total_produced_units,
    ROUND(
        SUM(energy_kwh) / NULLIF(SUM(produced_units), 0),
        4
    ) AS energy_kwh_per_unit
FROM production
GROUP BY machine_id
ORDER BY energy_kwh_per_unit DESC;


/* 16. Production and maintenance downtime by machine
   Combines independently summarised production and maintenance records.
   These are two recorded downtime measures; review definitions before
   adding them together or treating them as separate non-overlapping time. */
WITH production_summary AS (
    SELECT
        machine_id,
        SUM(downtime_hours) AS production_downtime_hours,
        SUM(operating_hours) AS operating_hours
    FROM production
    GROUP BY machine_id
),
maintenance_summary AS (
    SELECT
        machine_id,
        SUM(maintenance_downtime_hours) AS maintenance_downtime_hours,
        COUNT(*) AS maintenance_events
    FROM maintenance
    GROUP BY machine_id
)
SELECT
    m.machine_id,
    m.machine_name,
    ROUND(COALESCE(ps.production_downtime_hours, 0), 2) AS production_downtime_hours,
    ROUND(COALESCE(ms.maintenance_downtime_hours, 0), 2) AS maintenance_downtime_hours,
    COALESCE(ms.maintenance_events, 0) AS maintenance_events,
    ROUND(COALESCE(ps.operating_hours, 0), 2) AS operating_hours
FROM machines AS m
LEFT JOIN production_summary AS ps
    ON m.machine_id = ps.machine_id
LEFT JOIN maintenance_summary AS ms
    ON m.machine_id = ms.machine_id
ORDER BY production_downtime_hours DESC;

