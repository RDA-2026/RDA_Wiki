/*

Created By				: Matthew Rhoads

Date					: 2020/06/19
Funtion					: Generate Excel Template by exporting the module structure and it's data
Supporting Documents	: https://jira.isometrix.net/confluence/pages/viewpage.action?pageId=112759629

Source Location			: https://dev.azure.com/iso-dev/Technical%20Configuration/_git/ISOTSESourceCode?version=GBmain

----------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date				Change Code				Modified By				Reason for modification
----------------------------------------------------------------------------------------------------------------------------------------------------------
2021/07/19				0001					JJ Prinsloo				Added basic components for publishing to Azure DevOps.

----------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------

*/

/**************************************************************************************************************/
/***************************************** MODIFY: Configuration Variables ************************************/
/**************************************************************************************************************/

declare @config_LowestLevelInstance				varchar(max)		= '1713dd5f-a8a9-4348-83c3-2faffa5d4dd9'
declare @config_recordid						uniqueidentifier	= '1713dd5f-a8a9-4348-83c3-2faffa5d4dd9'

/**************************************************************************************************************/
/**************************************************************************************************************/

declare 
	 @eng										uniqueidentifier	= 'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'
	,@src_user									uniqueidentifier	= 'EC80A31D-DE71-4201-9CCF-2E373E06242B'	-- User defined source
	,@src_module								uniqueidentifier	= '5C72BF06-8F97-44BE-9200-53FC0E2590A3'	-- Module source
	,@src_checklist								uniqueidentifier	= '5E510EB0-497E-4DE0-89A5-9EC818BB18B5'	-- Checklist source
	,@src_system								uniqueidentifier	= 'B4B3EFD1-AA31-4CE4-8D98-E054937BFE0E'	-- System source

drop table if exists #data

if object_id('tempdb..#source_item_text') is null
begin

	select sourceid, sourceitemid, display_full as display, languageid into #source_item_text from iso_trans.source_item_level where isactive = 1 union
	select sourceid, sourceitemid, display_full as display, languageid from iso_trans.source_item_view where isactive = 1 union
	select sourceid, sourceitemid, display_full as display, languageid from iso_trans.source_item_user where isactive = 1 union
	select sourceid, sourceitemid, display_full as display, languageid from iso_trans.source_item_usergroup where isactive = 1 union
	select sourceid, sourceitemid, display_full as display, languageid from iso_trans.source_item_userdefined where isactive = 1 union
	select sourceid, sourceitemid, display_full as display, languageid from iso_trans.source_item_module where isactive = 1

	create index idx_temp_source_item_text on #source_item_text (sourceid, sourceitemid, languageid) include (display)
end

;with instances as (
	select mi.id, convert(varchar(max), mi.id) tree, 1 [level]
	from iso_core.t_module_instance mi
	where mi.ancid is null
	union all
	select mi.id, concat(i.tree, '|', mi.id), i.[level] + 1
	from iso_core.t_module_instance mi
		inner join instances i
		on mi.ancid = i.id
), final as (
	select distinct inc.[value] instanceid, _i.[level], i.tree, mdef.id moddefid, mdef.[name] moddefname, mit.[name] instancename--, i.parentinstancename
		, case when mdef.translatable = 1 then concat(mdeft.label, ' | ', l.[name]) else mdeft.label end moddeflabel, mdef.sourceid
		, case when mdef.translatable = 1 then l.id else null end languageid
		, s.sourcetypeid
		, mdef.translatable, mdef.x, mdef.y
		, isnull(convert(varchar(36), mi.ancid), '') parentinstanceid
	from instances i
		cross apply string_split(i.tree, '|') inc
		inner join instances _i
		on inc.[value] = _i.id
		inner join iso_core.t_module_instance mi
			inner join iso_core.t_module_instance_translation mit
			on mi.id = mit.moduleinstanceid
				and mit.languageid = @eng
		on inc.[value] = mi.id
		inner join iso_core.t_module_definition mdef
			left join iso_core.t_source s
			on mdef.sourceid = s.id
			inner join iso_static.t_control_type ct
			on mdef.controltypeid = ct.id
				and ct.functional = 1
			inner join iso_core.t_module_definition_translation mdeft
			on mdef.id = mdeft.moduledefinitionid
				and mdeft.languageid = @eng
		on mi.moduleid = mdef.moduleid
			and isnull(mdef.issystem, 0) = 0
			and isnull(mdef.issystem_other, 0) = 0
		cross join iso_core.t_language l
	where @config_LowestLevelInstance like concat('%', i.id, '%')
)

select f.*
	, isnull(mit.[name], '') parentinstancename
	, dense_rank() over (order by f.[level], f.instanceid) [row]
	, dense_rank() over (partition by f.instanceid order by f.y, f.x, f.moddefid) modrow
	, isnull(convert(varchar(max), m.recordnumber), '') recordnumber 
	, isnull(convert(varchar(max), m_ma_m.recordnumber), '') anc_recordnumber
	, isnull(convert(varchar(36), m.id), '') recordid, isnull(convert(varchar(36), ma.anc_recordid), '') anc_recordid
	, isnull(stuff((select concat('|', case when f.sourceid is not null then 
	
	
	REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
	REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
	REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
	REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
	REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
	REPLACE( REPLACE( REPLACE( REPLACE( 
	    sit.display
	,char(0x0000),'') ,char(0x0001),'') ,char(0x0002),'') ,char(0x0003),'') ,char(0x0004),'') 
	,char(0x0005),'') ,char(0x0006),'') ,char(0x0007),'') ,char(0x0008),'') ,char(0x000B),'') 
	,char(0x000C),'') ,char(0x000E),'') ,char(0x000F),'') ,char(0x0010),'') ,char(0x0011),'') 
	,char(0x0012),'') ,char(0x0013),'') ,char(0x0014),'') ,char(0x0015),'') ,char(0x0016),'') 
	,char(0x0017),'') ,char(0x0018),'') ,char(0x0019),'') ,char(0x001A),'') ,char(0x001B),'') 
	,char(0x001C),'') ,char(0x001D),'') ,char(0x001E),'') ,char(0x001F),'')


					when translatable = 1 then 
					
					REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
					REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
					REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
					REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
					REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
					REPLACE( REPLACE( REPLACE( REPLACE( 
					    mdt.value_nvarchar
					,char(0x0000),'') ,char(0x0001),'') ,char(0x0002),'') ,char(0x0003),'') ,char(0x0004),'') 
					,char(0x0005),'') ,char(0x0006),'') ,char(0x0007),'') ,char(0x0008),'') ,char(0x000B),'') 
					,char(0x000C),'') ,char(0x000E),'') ,char(0x000F),'') ,char(0x0010),'') ,char(0x0011),'') 
					,char(0x0012),'') ,char(0x0013),'') ,char(0x0014),'') ,char(0x0015),'') ,char(0x0016),'') 
					,char(0x0017),'') ,char(0x0018),'') ,char(0x0019),'') ,char(0x001A),'') ,char(0x001B),'') 
					,char(0x001C),'') ,char(0x001D),'') ,char(0x001E),'') ,char(0x001F),'')

					else concat(md.value_decimal, 
					
					REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
					REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
					REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
					REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
					REPLACE( REPLACE( REPLACE( REPLACE( REPLACE( 
					REPLACE( REPLACE( REPLACE( REPLACE( 
					    md.value_nvarchar
					,char(0x0000),'') ,char(0x0001),'') ,char(0x0002),'') ,char(0x0003),'') ,char(0x0004),'') 
					,char(0x0005),'') ,char(0x0006),'') ,char(0x0007),'') ,char(0x0008),'') ,char(0x000B),'') 
					,char(0x000C),'') ,char(0x000E),'') ,char(0x000F),'') ,char(0x0010),'') ,char(0x0011),'') 
					,char(0x0012),'') ,char(0x0013),'') ,char(0x0014),'') ,char(0x0015),'') ,char(0x0016),'') 
					,char(0x0017),'') ,char(0x0018),'') ,char(0x0019),'') ,char(0x001A),'') ,char(0x001B),'') 
					,char(0x001C),'') ,char(0x001D),'') ,char(0x001E),'') ,char(0x001F),''), 
					
					md.value_bit, md.value_datetime, md.value_time) end)
					 from iso_trans.t_module_data md
						left join iso_trans.t_module_data_translation mdt
						on md.id = mdt.moduledataid
							and isnull(f.translatable, 0) = 1
							and mdt.languageid = f.languageid
						left join #source_item_text sit
						on sit.sourceid = f.sourceid
							and sit.sourceitemid = md.value_uniqueidentifier
							and sit.languageid = @eng
					 where md.moduledefinitionid = f.moddefid
							and md.recordid = m.id
							and m.id = @config_recordid
							and isnull(case when f.sourceid is not null then sit.display 
							when translatable = 1 then mdt.value_nvarchar
							else concat(md.value_decimal, md.value_nvarchar, md.value_bit, md.value_datetime, md.value_time) end, '') <> ''
					 for xml path, type).value(N'.[1]',N'nvarchar(max)'), 1, 1, ''), '') [value]
into #data
from final f
	left join iso_trans.t_module m
	on f.instanceid = m.instanceid
	left join iso_trans.t_module_ancestor ma
		inner join iso_core.t_module_instance_translation mit
		on ma.anc_instanceid = mit.moduleinstanceid
			and mit.languageid = @eng
	on m.id = ma.recordid
		and ma.anc_instanceid = convert(uniqueidentifier, nullif(f.parentinstanceid, ''))

	left join iso_trans.t_module_ancestor m_ma on m_ma.recordid = m.id and m_ma.anc_instanceid = convert(uniqueidentifier, nullif(f.parentinstanceid, ''))
	left join iso_trans.t_module m_ma_m on m_ma_m.id = m_ma.anc_recordid

update #data set [value] = concat('***** VALUE EXCEEDS 32,700 characters!  ONLY SHOWING FIRST 30,000: ', left(replace(replace(replace(replace([value], char(10), ' '), char(13), ' '), 0xd0a, ' '), 0xd000a, ' '), 30000))
where len([value]) > 32700

declare @cnt int = 1, @sql nvarchar(max), @ins_id uniqueidentifier, @has_parent bit

while @cnt <= (select max([row]) from #data)
begin
	set @ins_id = (select top 1 instanceid from #data where [row] = @cnt)
	set @has_parent = (select top 1 case when isnull(parentinstanceid, '') = '' then 0 else 1 end from #data where [row] = @cnt)
	--select @sql = concat('select [Record Number], [Instance], [Instance Id]', case when @has_parent = 1 then ', [Parent Record Number], [Parent Instance], [Parent Instance Id]' end, stuff((select distinct concat(',[', d.moddeflabel, ']')
	select @sql = concat('select [Record Number*], [Instance]', case when @has_parent = 1 then ', [Parent Record Number*]' end, stuff((select distinct concat(',[', d.moddeflabel, ']')
				 from #data d
				 where d.instanceid = @ins_id
				 for xml path, type).value(N'.[1]',N'nvarchar(max)'), 1, 0, ''), ' from (select instancename [Instance], instanceid [Instance Id]', case when @has_parent = 1 then ', parentinstanceid [Parent Instance Id], parentinstancename [Parent Instance]' end
							, ', recordnumber [Record Number*]', case when @has_parent = 1 then ', anc_recordnumber [Parent Record Number*]' end, ', [value], moddeflabel from #data where instanceid = ''', @ins_id, ''') src pivot (max([value]) for moddeflabel in ('
		, stuff((select distinct concat(',[', d.moddeflabel, ']')
				 from #data d
				 where d.instanceid = @ins_id
				 for xml path, type).value(N'.[1]',N'nvarchar(max)'), 1, 1, ''), ') ) as pvt')
	exec (@sql)
	set @cnt = @cnt + 1
end