/* READ-ONLY (SELECT only). Lists every column of the 3 NJ audit tables plus their keys/indexes/checks. */
SELECT o.name AS table_name, c.column_id AS pos, c.name AS column_name,
       t.name + CASE WHEN t.name IN ('varchar','nvarchar','char','nchar')
                     THEN '(' + CASE WHEN c.max_length = -1 THEN 'max' WHEN t.name IN ('nvarchar','nchar') THEN CAST(c.max_length/2 AS varchar(6)) ELSE CAST(c.max_length AS varchar(6)) END + ')'
                     WHEN t.name = 'decimal' THEN '(' + CAST(c.precision AS varchar(3)) + ',' + CAST(c.scale AS varchar(3)) + ')' ELSE '' END AS data_type,
       c.is_nullable, c.is_identity, dc.definition AS default_value
FROM sys.objects o
JOIN sys.columns c ON c.object_id = o.object_id
JOIN sys.types t ON t.user_type_id = c.user_type_id
LEFT JOIN sys.default_constraints dc ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
WHERE o.type = 'U' AND o.name IN ('NJ_AuditItem','NJ_AuditItemFault','NJ_AuditItemHistory')
ORDER BY o.name, c.column_id;

SELECT o.name AS table_name, i.name AS index_name, i.type_desc, i.is_primary_key
FROM sys.indexes i JOIN sys.objects o ON o.object_id = i.object_id
WHERE o.type = 'U' AND o.name IN ('NJ_AuditItem','NJ_AuditItemFault','NJ_AuditItemHistory') AND i.name IS NOT NULL
ORDER BY o.name, i.index_id;

SELECT OBJECT_NAME(f.parent_object_id) AS table_name, f.name AS foreign_key, OBJECT_NAME(f.referenced_object_id) AS references_table
FROM sys.foreign_keys f WHERE OBJECT_NAME(f.parent_object_id) IN ('NJ_AuditItem','NJ_AuditItemFault','NJ_AuditItemHistory');

SELECT OBJECT_NAME(k.parent_object_id) AS table_name, k.name AS check_name, k.definition
FROM sys.check_constraints k WHERE OBJECT_NAME(k.parent_object_id) IN ('NJ_AuditItem','NJ_AuditItemFault','NJ_AuditItemHistory');
