
declare 
	@sourceid							uniqueidentifier = '56F967F8-528F-4B40-97FB-307278A4CEE2'
	,@languageid						uniqueidentifier = 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
	,@src_statevisible_visible			uniqueidentifier = '7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'

select 
	st.name
	,si.id
	,sit.display
from 
	iso_core.t_source					s
left join
	iso_core.t_source_translation		st	on	st.sourceid = s.id and st.languageid = @languageid
left join
	iso_core.t_source_item				si	on	si.sourceid = s.id and si.state_visible_id = @src_statevisible_visible
left join
	iso_core.t_source_item_translation	sit	on	sit.sourceitemid = si.id and sit.languageid = @languageid
where 
	s.id = @sourceid
;

