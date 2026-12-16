select 
	m.recordnumber
	,u.email
	,mda.dt
	,mdt.label
	,case 
		when mda.value_bit is not null then convert(nvarchar(max), mda.value_bit)
		when mda.value_nvarchar is not null then convert(nvarchar(max), mda.value_nvarchar)
		when mda.value_datetime is not null then convert(nvarchar(max), mda.value_datetime)
		when mda.value_uniqueidentifier is not null then convert(nvarchar(max), si.display)
	end as value
from iso_trans.t_module m 
left join iso_trans.t_module_data_audit mda
on mda.recordid = m.id
left join iso_core.t_user u
on u.id = mda.audituserid 
left join iso_trans.t_source_item_text si
on si.sourceitemid = mda.value_uniqueidentifier
and si.languageid = (select top 1 id from iso_core.t_language where [name] = 'English')
left join iso_core.t_module_definition_translation mdt 
on mda.moduledefinitionid = mdt.moduledefinitionid 
and mdt.languageid = (select top 1 id from iso_core.t_language where [name] = 'English')
where m.instanceid = '8B15D7C0-249B-4FB8-831F-628A0547046B' 
and m.recordnumber = 21243
order by mda.dt desc