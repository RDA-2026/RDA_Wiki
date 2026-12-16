
	--	'2D4B7042-3E2E-495C-A77F-1642D10D5F1E'
	--,'E686D312-3E2F-4E66-9EAD-AC71C09267DD'
	--,'C9BF4B41-F36D-48FC-8F3F-FE6BC39DEE07'
	--,'24C19E40-7FAC-403B-B5F1-199BE6833849'
	--,'190D982F-D333-4122-8ACE-9A342B8359BC'
	--,'2A91B334-A8CC-4FD6-8D7D-01BC35649F02'
	--,'D0DC2467-E0D2-4AB2-BC47-B8987BA93E91'
	--,'C3D85A7C-5A22-4F19-ACB2-9F155247E6DF'
	--,'8665057E-FB62-4980-8836-FAF6500D7FC1'
	--,'8A447FB6-6918-4943-9FEE-D8446F98D7CA'
	--,'642A8772-F341-456B-A758-8305D48537BE'
	--,'CE3EB317-F71C-49D7-9E90-0FC9C780A3C1'
	--,'62D4AF52-271E-4D57-9BA4-6A270249FF36'
	--,'0AC1816F-DEBD-42C7-8856-0A562190DAFB'


Declare 
	@LastImport  datetime
	,@hierarchyint int 

set @hierarchyint = (select hierarchy_int from iso_core.t_module_instance where id='E686D312-3E2F-4E66-9EAD-AC71C09267DD')

select @hierarchyint
--select max(dt_insert) from iso_trans.t_mat_audit_record where instanceid='1B0044DE-2C55-488C-9850-75C417EED9C8'


 --SQL
 ;   with Instances as (
Select distinct
	c.name as ModuleName
	,b.name as InstanceName
	,a.moduleid
	,b.moduleinstanceid
	,case when ancid is null then 1 else 0 end as MainModule
	, a.hierarchy.GetAncestor(a.hierarchy.GetLevel()-1).ToString() Hierarchy_Lvl1
	, a.hierarchy.ToString() Hierarchy
	,(Select Count(1) From iso_trans.t_module m Where m.instanceid = a.id) As RecordCount
	,(Select Count(1) From iso_trans.t_module_audit m Where m.instanceid = a.id) As AuditRecordCount
	,(Select Min(m.recordnumber) From iso_trans.t_module m Where m.instanceid = a.id) As MinRecordNumber
	,(Select Max(m.recordnumber) From iso_trans.t_module m Where m.instanceid = a.id) As MaxRecordNumber
	,(Select Min(m.recordnumber) From iso_trans.t_module_audit m Where m.instanceid = a.id) As MinAuditRecordNumber
	,(Select Max(m.recordnumber) From iso_trans.t_module_audit m Where m.instanceid = a.id) As MaxAuditRecordNumber
	,(Select Count(1) From iso_core.t_module_level_view m Where m.moduleid = a.moduleid) As LevelViewRecordCount
	,(Select Count(1) From iso_core.t_module_level_view_audit m Where m.moduleid = a.moduleid) As LevelViewAuditRecordCount
From 
	iso_core.t_module_instance a
		Join iso_core.t_module_instance_translation b on b.moduleinstanceid = a.id And b.languageid = N'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
		Join iso_core.t_module_translation c on c.moduleid = a.moduleid And c.languageid = N'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
		-- join iso_trans.t_mat_audit_record	ma	on	ma.instanceid	=	a.id and ma.dt_insert ='2021-03-15 08:50:14.5070000'
where c.name not like '%XX%'
and b.name not like '%XX%'

	)

select getdate(),Modulename,'<Status>',InstanceName,moduleinstanceid,hierarchy,recordcount from Instances where recordcount >1 and hierarchy like '/184/%'
--select getdate(),Modulename,'<Status>',InstanceName,moduleinstanceid,hierarchy,recordcount from Instances where recordcount >1 and hierarchy like concat('/', cast(@hierarchyint as nvarchar(255)),'/%')

order by Hierarchy 


--(select distinct hierarchy_lvl1 from Instances where recordcount >0)
-- Insert Into [iso_bespoke].[t_sense_instances]
--	 SELECT 
--		 '$(vSenseApplicationName)' as SenseApp,t.moduleinstanceid as instanceid,t.moduleid,'0' as applyrecordlevelsec
	
--	FROM 
--		Instances t inner join HasData h on h.hierarchy_lvl1 =t.hierarchy_lvl1
    ; 

