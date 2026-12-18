/* =====================================================================
   SQL QUERY GLOSSARY (AdventureWorks2022)
   ---------------------------------------------------------------------
   Section 1: Core Business KPIs (Internal Diagnostics — PHASE 01)
   Section 2: Simulation Support Queries (PHASE 02 — TBD)
   Section 3: Extra Queries (Other Useful Queries)

   Category Tags:
   [SLS] Sales / Commercial
   [OPS] Quality / Operations
   [HR]  HR / Structure

   Temporal Note: Sales and purchasing records span from 2011 to June 2014.
   ===================================================================== */



/* =====================================================================
   SECTION 1 — CORE BUSINESS KPIs (PHASE 01)
   ===================================================================== */


-- [SLS] 1.1 TOP-SELLING PRODUCTS (By Volume and Revenue)

SELECT TOP 10   p.ProductID,
                p.Name AS ProductName,
                SUM(sod.OrderQty) AS TotalUnitsSold,
                ROUND(SUM(sod.LineTotal), 2) AS ProductRevenue

FROM            Sales.SalesOrderDetail sod
                    INNER JOIN Production.Product p 
                        ON sod.ProductID = p.ProductID

GROUP BY        p.ProductID, p.Name

ORDER BY        ProductRevenue DESC;



-- [SLS] 1.2 REVENUE (SubTotal), TOTALDUE, AND FREIGHT BY YEAR
 -- Note: Freight serves as a logistics proxy and bridges into PHASE 02 (fuel cost simulation).

SELECT      YEAR(OrderDate) AS OrderYear,
            COUNT(SalesOrderID) AS TotalOrders,
            ROUND(SUM(SubTotal), 2) AS ProductRevenue_SubTotal,
            ROUND(SUM(Freight), 2) AS SalesFreightCost,
            ROUND(SUM(TaxAmt), 2) AS TaxAmount,
            ROUND(SUM(TotalDue), 2) AS TotalInvoiced_TotalDue

FROM        Sales.SalesOrderHeader

GROUP BY    YEAR(OrderDate)

ORDER BY    OrderYear;



-- [OPS] 1.3 SUPPLIER EXPENSES / PURCHASES BY YEAR

SELECT      YEAR(OrderDate) AS OrderYear,
            COUNT(PurchaseOrderID) AS TotalPurchaseOrders,
            ROUND(SUM(SubTotal), 2) AS PurchasedGoodsCost,
            ROUND(SUM(Freight), 2) AS PurchasingFreightCost,
            ROUND(SUM(TotalDue), 2) AS TotalSupplierSpend

FROM        Purchasing.PurchaseOrderHeader

GROUP BY    YEAR(OrderDate)

ORDER BY    OrderYear;



-- [OPS] 1.4 PRODUCTS WITH MOST REJECTIONS (Supplier Receiving Side)
 -- Note: Customer return records do not exist in this schema; RejectedQty is used as a quality proxy.

SELECT TOP 10   p.ProductID,
                p.Name AS ProductName,
                SUM(pod.OrderQty) AS QtyOrdered,
                SUM(pod.RejectedQty) AS QtyRejected,
                ROUND((SUM(pod.RejectedQty) * 100.0) / NULLIF(SUM(pod.OrderQty), 0), 2) AS RejectionRatePct

FROM            Purchasing.PurchaseOrderDetail pod
                    INNER JOIN Production.Product p 
                        ON pod.ProductID = p.ProductID

WHERE           pod.RejectedQty > 0

GROUP BY        p.ProductID, p.Name

ORDER BY        QtyRejected DESC;



-- [HR] 1.5 BASE PAYROLL ESTIMATE AND TENURE (HR / Structure)
 -- Note: Reference date is set to 2014-06-30 for temporal consistency with sales data.

WITH LatestPayRate AS (  -- To Build a CTE from salary history in order to get the latest pay changes
            
     SELECT BusinessEntityID,
            Rate,
            PayFrequency,
            ROW_NUMBER() OVER (PARTITION BY BusinessEntityID ORDER BY RateChangeDate DESC) AS rn
    
     FROM   HumanResources.EmployeePayHistory )
                      

SELECT      e.JobTitle,
            COUNT(e.BusinessEntityID) AS EmployeeCount,
            ROUND(AVG(DATEDIFF(YEAR, e.HireDate, '2014-06-30')), 1) AS AvgTenureYears, 
            ROUND(SUM(
                CASE 
                    WHEN lp.PayFrequency = 1 THEN lp.Rate * 12   -- Monthly (approx.)
                    ELSE lp.Rate * 2080                          -- Hourly (40h x 52 weeks)
                END
                      ), 2) AS EstimatedAnnualBasePayroll -- Annualize only the latest rate per employee (approx. monthly vs. hourly)

FROM        HumanResources.Employee e
                INNER JOIN LatestPayRate lp 
                    ON e.BusinessEntityID = lp.BusinessEntityID 
                        AND lp.rn = 1 -- Keep only the most recent salary row (rn = 1) to avoid double-counting history.

WHERE       e.CurrentFlag = 1 -- Exclude former employees so payroll reflects active staff only.

GROUP BY    e.JobTitle

ORDER BY    EstimatedAnnualBasePayroll DESC;



-- [SLS] 1.6 ESTIMATED GROSS MARGIN (Revenue vs. Standard Product Cost)
 -- Note: Excludes payroll, OPEX, and freight (to avoid line-level duplication; see 1.2 for freight).
 -- Note: Serves as a baseline margin input for PHASE 02 scenario comparisons.
 -- Note: Data of 2014 only available until June

SELECT      YEAR(soh.OrderDate) AS OrderYear,
            ROUND(SUM(sod.LineTotal), 2) AS Revenue,
            ROUND(SUM(sod.OrderQty * p.StandardCost), 2) AS StandardProductCost,
            ROUND(SUM(sod.LineTotal) - SUM(sod.OrderQty * p.StandardCost), 2) AS EstimatedGrossMargin

FROM        Sales.SalesOrderDetail sod
                INNER JOIN Sales.SalesOrderHeader soh 
                    ON sod.SalesOrderID = soh.SalesOrderID
                        INNER JOIN Production.Product p 
                            ON sod.ProductID = p.ProductID

GROUP BY    YEAR(soh.OrderDate)

ORDER BY    OrderYear;



/* =====================================================================
   SECTION 2 — SIMULATION SUPPORT QUERIES (PHASE 02)
   ===================================================================== */

-- [To be populated during PHASE 02 — fuel cost shock, scenario deltas, and payback modeling]




/* =====================================================================
   SECTION 3 — EXTRA QUERIES (OTHER USEFUL QUERIES)
   ===================================================================== */


-- [OPS] 3.1 PRODUCT CATALOG STATISTICAL SUMMARY (Total, Min, Max, Average Price)

SELECT      COUNT(*) AS TotalProducts,
            MIN(ListPrice) AS MinPrice,
            MAX(ListPrice) AS MaxPrice,
            ROUND(AVG(ListPrice), 2) AS AvgPrice

FROM        Production.Product;



-- [OPS] 3.2 DATA QUALITY AUDIT: PRODUCTS WITH NO ASSIGNED COLOR (NULLs)

SELECT      ProductID,
            Name AS ProductName,
            Color,
            ListPrice

FROM        Production.Product

WHERE       Color IS NULL

ORDER BY    Name ASC;



-- [SLS] 3.3 UNSOLD PRODUCTS (Zero Recorded Sales / Idle Catalog)

SELECT      p.ProductID,
            p.Name AS ProductName,
            p.ListPrice

FROM        Production.Product p
                LEFT JOIN Sales.SalesOrderDetail sod 
                    ON p.ProductID = sod.ProductID

WHERE       sod.SalesOrderID IS NULL

ORDER BY    p.Name ASC;



-- [SLS] 3.4 RECURRING CUSTOMERS (More than 20 Orders Placed)

SELECT      CustomerID,
            COUNT(SalesOrderID) AS OrderCount

FROM        Sales.SalesOrderHeader

GROUP BY    CustomerID

HAVING      COUNT(SalesOrderID) > 20

ORDER BY    OrderCount DESC;



-- [OPS] 3.5 AVERAGE LIST PRICE BY COLOR (Excluding NULLs, Filtered to Averages > 200)

SELECT      Color,
            ROUND(AVG(ListPrice), 2) AS AverageListPrice

FROM        Production.Product

WHERE       Color IS NOT NULL

GROUP BY    Color

HAVING      AVG(ListPrice) > 200

ORDER BY    AverageListPrice DESC;



-- [SLS] 3.6 2013 ORDER SAMPLE WITH TOTALDUE BETWEEN 1,000 AND 5,000

SELECT      SalesOrderID,
            OrderDate,
            CustomerID,
            ROUND(TotalDue, 2) AS TotalDue

FROM        Sales.SalesOrderHeader

WHERE       OrderDate >= '2013-01-01' 
AND         OrderDate <  '2014-01-01'
AND         TotalDue BETWEEN 1000 AND 5000

ORDER BY    TotalDue DESC;



-- [SLS] 3.7 REVENUE MIX: B2B (RESELLER / STORE) VS. B2C (ONLINE / INDIVIDUAL)
 -- Note: OnlineOrderFlag = 0 indicates B2B/salesperson-assisted orders; = 1 indicates B2C online orders.

SELECT      CASE 
                WHEN OnlineOrderFlag = 0 THEN 'B2B (Reseller / Offline)'
                ELSE 'B2C (Online / Individual)'
            END AS SalesChannel,
            COUNT(SalesOrderID) AS TotalOrders,
            ROUND(SUM(SubTotal), 2) AS ProductRevenue_SubTotal,
            ROUND(SUM(SubTotal) * 100.0 / SUM(SUM(SubTotal)) OVER (), 2) AS RevenueSharePct,
            ROUND(AVG(SubTotal), 2) AS AvgOrderValue

FROM        Sales.SalesOrderHeader

GROUP BY    OnlineOrderFlag

ORDER BY    ProductRevenue_SubTotal DESC;



-- [OPS] 3.8 LOCATE COLUMN ACROSS TABLES (Schema Discovery)
 -- Note: Useful to identify which table(s) contain a specific column without inspecting objects one by one.

SELECT      TABLE_SCHEMA,
            TABLE_NAME

FROM        INFORMATION_SCHEMA.COLUMNS

WHERE       COLUMN_NAME = 'BusinessEntityID'
ORDER BY    TABLE_SCHEMA, TABLE_NAME;
