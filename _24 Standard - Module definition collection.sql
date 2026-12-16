declare 
	@moduleid uniqueidentifier = '488F17A9-DFCB-45FC-8966-F5E9D4CACBAB' -- '397F9E40-93E0-4630-B079-66BFC1C0E00E'
	,@module_shortname nvarchar(10) = '_uare_' -- '_ua_'
	,@languageid uniqueidentifier = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
	,@exclude_control uniqueidentifier = 'AA7546C3-9888-4273-8047-F10B7298CEEE'
	,@source_control uniqueidentifier = 'AAD95191-5C6E-4CDC-84B3-F066F253F2D9'
	

select 
	m.id
	,mdt.label
	,md.id
	,'@moddef' + @module_shortname + mdt.label + ' uniqueidentifier = ''' + cast(md.id as nvarchar(255)) + ''''
from iso_core.t_module m
left join iso_core.t_module_definition md
on md.moduleid = m.id 
left join iso_core.t_module_definition_translation mdt
on mdt.moduledefinitionid = md.id
and mdt.languageid = @languageid
where m.id = @moduleid
and md.issystem is null 
and md.controltypeid <> @exclude_control
order by mdt.label asc 


select 
	m.id
	,mdt.label
	,md.id
	,'@src' + @module_shortname + mdt.label + ' uniqueidentifier = ''' + cast(md.sourceid as nvarchar(255)) + ''''
from iso_core.t_module m
left join iso_core.t_module_definition md
on md.moduleid = m.id
left join iso_core.t_module_definition_translation mdt
on mdt.moduledefinitionid = md.id
and mdt.languageid = @languageid
where m.id = @moduleid
and md.issystem is null 
and md.controltypeid = @source_control
order by mdt.label asc 