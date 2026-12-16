WITH OrgStructure
as
(
       SELECT levelid
              ,m.ancid
              ,a.name as Level1
              ,CAST(NULL as NVARCHAR(MAX)) as Level2
              ,CAST(NULL as NVARCHAR(MAX)) as Level3
              ,CAST(NULL as NVARCHAR(MAX)) as Level4
              ,CAST(NULL as NVARCHAR(MAX)) as Level5
              ,CAST(NULL as NVARCHAR(MAX)) as Level6
              ,CAST(NULL as NVARCHAR(MAX)) as Level7
              ,CAST(NULL as NVARCHAR(MAX)) as Level8
              ,CAST(NULL as NVARCHAR(MAX)) as Level9
              ,CAST(NULL as NVARCHAR(MAX)) as Level10
              ,CAST(NULL as NVARCHAR(MAX)) as Level11
              ,0  as Level
              ,Hierarchy.ToString() as 'Hierarchy'
       FROM iso_core.t_level m
    join iso_core.t_level_translation a on m.id = a.levelid
    and a.languageid = N'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
       WHERE m.state_visible_id='7708B71B-F0D7-4ABF-99B9-81EAFC9286FE' and m.ancid is null
       UNION ALL
       SELECT 
              Child.id
              ,Child.ancid
              ,Level1
              ,CASE WHEN Level+1 = 1 THEN a.name  ELSE Level2 END
              ,CASE WHEN Level+1 = 2 THEN a.name  ELSE Level3 END
              ,CASE WHEN Level+1 = 3 THEN a.name  ELSE Level4 END
              ,CASE WHEN Level+1 = 4 THEN a.name  ELSE Level5 END
              ,CASE WHEN Level+1 = 5 THEN a.name  ELSE Level6 END
              ,CASE WHEN Level+1 = 6 THEN a.name  ELSE Level7 END
              ,CASE WHEN Level+1 = 7 THEN a.name  ELSE Level8 END
              ,CASE WHEN Level+1 = 8 THEN a.name  ELSE Level9 END
              ,CASE WHEN Level+1 = 9 THEN a.name  ELSE Level10 END
              ,CASE WHEN Level+1 = 10 THEN a.name  ELSE Level11 END
              ,Level+1
              ,child.Hierarchy.ToString()
       FROM OrgStructure
       JOIN iso_core.t_level child
       ON child.ancid = OrgStructure.levelid
     join iso_core.t_level_translation a on child.id = a.levelid
       WHERE a.languageid = N'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
          and child.state_visible_id='7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
    
)

select * from OrgStructure