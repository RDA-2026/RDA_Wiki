declare  
	@xml										xml									=	'<iso sessionuserid="B1F0CC77-9EDB-42F6-8396-215129902927" sessionid="10B64009-9D16-4DF9-9103-706F4A25697D" proxyuserid="" languageid="A50A7F35-56F8-451E-82D9-946BD9ADEDB4"></iso>'
	,@recordid_event							uniqueidentifier					=	'5fac5808-9dd4-469d-885c-428d66c0c8f8'	--	'1b7e2e12-7658-4624-9540-193e5e48265b'
	,@instanceid_event							uniqueIdentifier					=	'0B2C6ED4-CC58-477E-931E-7949371422D0'	--	Instance Name
	,@moduleid									uniqueidentifier					=	'92E56296-C110-4E25-9845-4252744B5786'
	,@recordnumber								int									=	4257
	,@ModDefId_ActionStatus						uniqueidentifier					=	'FEEDA1FF-BDED-41F2-A970-81E75BE28850'
	,@ModDefId_FindingsStatus					uniqueidentifier					=	'763B9B77-A105-47D2-8AED-10F4D0E482DE'
	,@ModDefId_IncidentStatus					uniqueidentifier					=	'B1667955-9616-471C-BBEC-14F334A90E65'
;

select 
	distinct
	m_dev.*
from 
	iso_trans.t_module				m
left join 
	iso_trans.t_module_data			md_fin		on	m.id							=	md_fin.recordid 
												and md_fin.moduledefinitionid		=	@ModDefId_FindingsStatus
left join 
	iso_trans.t_module_ancestor		ma			on	m.id							=	ma.recordid
join
	iso_trans.t_module				m_dev		on	m_dev.id						=	ma.anc_recordid
												and	m_dev.instanceid				=	ma.anc_instanceid
left join
	iso_trans.t_module_data			md_dev		on	md_dev.recordid					=	m_dev.id
												and	md_dev.moduledefinitionid		=	@ModDefId_IncidentStatus
left join
	iso_trans.t_module_data			md_fin_act	on	md_fin_act.recordid				=	ma.anc_recordid
												and	md_fin_act.moduledefinitionid	=	@ModDefId_ActionStatus
where 
	m.instanceid								=	@instanceid_event
and 
	m.moduleid									=	@moduleid
and
	m_dev.dv										<=	'2022-01-01'
and	
	(
		md_fin.value_uniqueidentifier			=	'7C370604-C48A-445C-A966-780A52758AB8'
	OR
		md_fin_act.value_uniqueidentifier		in	('411FDC48-65ED-4C2F-9736-8328A2E08A10', 'CE204A31-40C0-46E0-9078-EFD2D6D372D1')
	)
and
	md_dev.value_uniqueidentifier				=	'E2D37FA3-2C18-409A-921D-93CD1D1D2E4F'
--order by 
--	m.dv										desc
--and 
--	m.recordnumber								=	@recordnumber	-- PUT THIS BACK WHEN TESTING FOR ONE RECORD
