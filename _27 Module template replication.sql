/* =====================================================================
   Module template replication
   ---------------------------------------------------------------------
   Introduction
   Creates a new module template as a copy of an existing one, so a
   template does not have to be rebuilt by hand or loaded from a staging
   table. The source template is read from iso_core.t_module and
   iso_core.t_module_definition (plus their translations, phases, mobile
   definitions, solution map and dependents) and sent to
   iso_core.spe_module as <iso><item>...</item></iso> XML.

   How to use
   1. Set @sourcemoduleid (template to copy) and @newmodulename.
   2. Run with @pass = 1, @debug = 1 to inspect the XML, then @debug = 0.
   3. Run again with @pass = 2 (same parameters) to copy the dependents.
   4. Run with @pass = 3 to verify the clone (read-only, see below).

   Details
   Clone an existing module template (@sourcemoduleid) into a NEW module
   template (@newmodulename) by feeding iso_core.spe_module with XML that
   is built straight from the iso_core tables. No staging table.

   Run the script twice, same parameters, @pass = 1 then @pass = 2.

   @pass = 1  create the core of the new module
              - every id and rv is blank, so spe_module INSERTS (it assigns newid())
              - rows are linked by idx / phase_number / row (spe_module resolves them)
              - module, translation, definition, definition translation,
                search, result, solution map, phase, phase translation,
                phase definition, mobile phase definition

   @pass = 2  apply the dependents now that the new definitions have real ids
              - the new module is sent complete (real ids + rv) so nothing is deleted
                (spe_module deletes rows that are missing from the XML)
              - dependents are read from the SOURCE module and inserted
                (blank ids): triggers (control/condition/action), databinding,
                formulacontrol, definition property, definition translation
                default, process flow group (+conditions), module attribute,
                definition attribute
              - every source definition / phase / module GUID found in the XML
                (references, value text, formula_js, formula_sql, style) is
                replaced with the GUID of the matching new row (matched by
                definition idx and phase_number)

   @pass = 3  verification only, nothing is sent to spe_module
              - row counts per table, source against new module
              - integrity checks (all must be 0): source idx missing, references
                that still point at the source module, visible / readonly /
                mandatory differences per definition idx and phase
              - result column [status] shows OK or MISMATCH per line

   @debug = 1 shows the XML only, @debug = 0 executes spe_module (pass 1 and 2).

   Not copied: search default values (search/item/default).
   identifier and attributeid are ignored by design.
   ===================================================================== */

drop table if exists #guidmap
drop table if exists #trigger
drop table if exists #pfgroup
drop table if exists #modattr
drop table if exists #check

declare

	@sourcemoduleid uniqueidentifier = 'b1d9f689-5276-4956-9ab4-199bd049e2fa'
	,@newmodulename nvarchar(255) = N'Security Risk Management Replicated'
	,@pass int = 3
	,@debug int = 1
	,@requestinguserid uniqueidentifier = 'A0F23DB3-E96A-4E31-9C0A-B411663FCCA0'
	,@sessionuserid uniqueidentifier
	,@sessionid uniqueidentifier
	,@languageid uniqueidentifier
	,@newmoduleid uniqueidentifier
	,@coremoduleid uniqueidentifier
	,@default_value uniqueidentifier = 'CF193C51-090E-4E6E-B8A7-95BB7F4339B0'
	,@xml xml
	,@xmltext nvarchar(max)
	,@n int
	,@maxn int
	,@srcid uniqueidentifier
	,@tgtid uniqueidentifier

-- ---------------------------------------------------------------------
-- resolve session / language
-- ---------------------------------------------------------------------
select top 1
	@sessionid = s.id
	,@sessionuserid = l.userid
from iso_core.t_user u
join iso_core.t_login l
on l.userid = u.id
join iso_core.t_session s
on s.loginid = l.id
where u.id = @requestinguserid
order by l.sq desc;

select
	@languageid = isnull(
		(
			select l.languageid
			from iso_core.fn_inline_language(@sessionuserid) l
		)
		,(
			select top 1 id
			from iso_core.t_language
			where [name] = 'English'
		)
	);

-- ---------------------------------------------------------------------
-- resolve and guard the new module
-- ---------------------------------------------------------------------
select top 1
	@newmoduleid = mt.moduleid
from iso_core.t_module_translation mt
where mt.[name] = @newmodulename
and mt.moduleid <> @sourcemoduleid;

if @pass not in (1, 2, 3)
	throw 50000, N'@pass must be 1, 2 or 3', 1;

if not exists (select 1 from iso_core.t_module where id = @sourcemoduleid)
	throw 50000, N'source module not found', 1;

if @pass = 1 and @newmoduleid is not null
	throw 50000, N'a module with @newmodulename already exists, run @pass = 2 or choose another name', 1;

if @pass in (2, 3) and @newmoduleid is null
	throw 50000, N'new module not found, run @pass = 1 first', 1;

if @pass = 2
and @debug = 0
and (
	exists (select 1 from iso_core.t_module_trigger where moduleid = @newmoduleid)
	or exists (select 1 from iso_core.t_module_attribute where moduleid = @newmoduleid)
	or exists (
		select 1
		from iso_core.t_module_definition_data_binding b
		join iso_core.t_module_definition d
		on d.id = b.moduledefinitionid
		where d.moduleid = @newmoduleid
	)
	or exists (
		select 1
		from iso_core.t_module_definition_formula_control fc
		join iso_core.t_module_definition d
		on d.id = fc.moduledefinitionid
		where d.moduleid = @newmoduleid
	)
	or exists (
		select 1
		from iso_core.t_module_definition_property p
		join iso_core.t_module_definition d
		on d.id = p.moduledefinitionid
		where d.moduleid = @newmoduleid
	)
	or exists (
		select 1
		from iso_core.ModuleProcessFlowGroup g
		join iso_core.t_module_process_flow pf
		on pf.id = g.ProcessFlowId
		where pf.moduleid = @newmoduleid
	)
)
	throw 50000, N'@pass = 2 was already applied to the new module (dependents exist), blank ids would duplicate them', 1;

-- pass 1 reads the source module, pass 2 reads the new module (real ids + rv)
select
	@coremoduleid = case when @pass = 1 then @sourcemoduleid else @newmoduleid end;

-- ---------------------------------------------------------------------
-- pass 3: verification only, nothing is sent to spe_module
-- ---------------------------------------------------------------------
if @pass = 3
begin
	create table #check (
		item nvarchar(80)
		,src int
		,tgt int
	)

	-- row counts per table, source (side 1) against new (side 2)
	;with m as (
		select
			1 as side
			,@sourcemoduleid as id
		union all
		select
			2
			,@newmoduleid
	)
	,c as (
		select m.side, N'01 module translation' as item, count(*) as n
		from m
		join iso_core.t_module_translation x
		on x.moduleid = m.id
		group by m.side

		union all
		select m.side, N'02 solution map', count(*)
		from m
		join iso_core.t_solution_map x
		on x.moduleid = m.id
		group by m.side

		union all
		select m.side, N'03 definition', count(*)
		from m
		join iso_core.t_module_definition x
		on x.moduleid = m.id
		group by m.side

		union all
		select m.side, N'04 definition (search)', count(*)
		from m
		join iso_core.t_module_definition x
		on x.moduleid = m.id
		where x.search_order is not null
		group by m.side

		union all
		select m.side, N'05 definition (result)', count(*)
		from m
		join iso_core.t_module_definition x
		on x.moduleid = m.id
		where x.result_order is not null
		group by m.side

		union all
		select m.side, N'06 definition translation', count(*)
		from m
		join iso_core.t_module_definition d
		on d.moduleid = m.id
		join iso_core.t_module_definition_translation x
		on x.moduledefinitionid = d.id
		group by m.side

		union all
		select m.side, N'07 definition translation default', count(*)
		from m
		join iso_core.t_module_definition d
		on d.moduleid = m.id
		join iso_core.t_module_definition_translation t
		on t.moduledefinitionid = d.id
		join iso_core.t_module_definition_translation_default x
		on x.moduledefinitiontranslationid = t.id
		group by m.side

		union all
		select m.side, N'08 phase', count(*)
		from m
		join iso_core.t_module_process_flow x
		on x.moduleid = m.id
		group by m.side

		union all
		select m.side, N'09 phase translation', count(*)
		from m
		join iso_core.t_module_process_flow p
		on p.moduleid = m.id
		join iso_core.t_module_process_flow_translation x
		on x.processflowid = p.id
		group by m.side

		union all
		select m.side, N'10 phase definition', count(*)
		from m
		join iso_core.t_module_process_flow p
		on p.moduleid = m.id
		join iso_core.t_module_process_flow_definition x
		on x.processflowid = p.id
		group by m.side

		union all
		select m.side, N'11 mobile phase definition', count(*)
		from m
		join iso_core.t_module_process_flow p
		on p.moduleid = m.id
		join iso_core.t_mobile_process_flow_definition x
		on x.processflowid = p.id
		group by m.side

		union all
		select m.side, N'12 process flow group', count(*)
		from m
		join iso_core.t_module_process_flow p
		on p.moduleid = m.id
		join iso_core.ModuleProcessFlowGroup x
		on x.ProcessFlowId = p.id
		group by m.side

		union all
		select m.side, N'13 process flow group condition', count(*)
		from m
		join iso_core.t_module_process_flow p
		on p.moduleid = m.id
		join iso_core.ModuleProcessFlowGroup g
		on g.ProcessFlowId = p.id
		join iso_core.ModuleProcessFlowGroupCondition x
		on x.ProcessFlowGroupId = g.Id
		group by m.side

		union all
		select m.side, N'14 databinding', count(*)
		from m
		join iso_core.t_module_definition d
		on d.moduleid = m.id
		join iso_core.t_module_definition_data_binding x
		on x.moduledefinitionid = d.id
		group by m.side

		union all
		select m.side, N'15 formula control', count(*)
		from m
		join iso_core.t_module_definition d
		on d.moduleid = m.id
		join iso_core.t_module_definition_formula_control x
		on x.moduledefinitionid = d.id
		group by m.side

		union all
		select m.side, N'16 definition property', count(*)
		from m
		join iso_core.t_module_definition d
		on d.moduleid = m.id
		join iso_core.t_module_definition_property x
		on x.moduledefinitionid = d.id
		group by m.side

		union all
		select m.side, N'17 definition attribute', count(*)
		from m
		join iso_core.t_module_definition d
		on d.moduleid = m.id
		join iso_core.t_module_definition_attribute x
		on x.moduledefinitionid = d.id
		group by m.side

		union all
		select m.side, N'18 module attribute', count(*)
		from m
		join iso_core.t_module_attribute x
		on x.moduleid = m.id
		group by m.side

		union all
		select m.side, N'19 trigger', count(*)
		from m
		join iso_core.t_module_trigger x
		on x.moduleid = m.id
		group by m.side

		union all
		select m.side, N'20 trigger control', count(*)
		from m
		join iso_core.t_module_trigger t
		on t.moduleid = m.id
		join iso_core.t_module_trigger_control x
		on x.moduletriggerid = t.id
		group by m.side

		union all
		select m.side, N'21 trigger condition', count(*)
		from m
		join iso_core.t_module_trigger t
		on t.moduleid = m.id
		join iso_core.t_module_trigger_condition x
		on x.moduletriggerid = t.id
		group by m.side

		union all
		select m.side, N'22 trigger action', count(*)
		from m
		join iso_core.t_module_trigger t
		on t.moduleid = m.id
		join iso_core.t_module_trigger_action x
		on x.moduletriggerid = t.id
		group by m.side
	)
	insert into #check (
		item
		,src
		,tgt
	)
	select
		c.item
		,isnull(sum(case when c.side = 1 then c.n end), 0)
		,isnull(sum(case when c.side = 2 then c.n end), 0)
	from c
	group by c.item

	-- integrity checks, expected value (src) is always 0
	insert into #check (
		item
		,src
		,tgt
	)
	select
		N'90 source idx missing in new module'
		,0
		,count(*)
	from iso_core.t_module_definition sd
	where sd.moduleid = @sourcemoduleid
	and not exists (
		select 1
		from iso_core.t_module_definition nd
		where nd.moduleid = @newmoduleid
		and nd.idx = sd.idx
	)

	insert into #check (
		item
		,src
		,tgt
	)
	select
		N'91 new definition still points at source definition (ref / anc)'
		,0
		,count(*)
	from iso_core.t_module_definition nd
	where nd.moduleid = @newmoduleid
	and (
		nd.refmoduledefinitionid in (select id from iso_core.t_module_definition where moduleid = @sourcemoduleid)
		or nd.ancid in (select id from iso_core.t_module_definition where moduleid = @sourcemoduleid)
	)

	insert into #check (
		item
		,src
		,tgt
	)
	select
		N'92 new module level / view / document control points at source'
		,0
		,count(*)
	from iso_core.t_module nm
	where nm.id = @newmoduleid
	and (
		nm.levelcontrol in (select id from iso_core.t_module_definition where moduleid = @sourcemoduleid)
		or nm.viewcontrol in (select id from iso_core.t_module_definition where moduleid = @sourcemoduleid)
		or nm.documentcontrol in (select id from iso_core.t_module_definition where moduleid = @sourcemoduleid)
	)

	insert into #check (
		item
		,src
		,tgt
	)
	select
		N'93 new phase definition linked_control points at source'
		,0
		,count(*)
	from iso_core.t_module_process_flow np
	join iso_core.t_module_process_flow_definition x
	on x.processflowid = np.id
	where np.moduleid = @newmoduleid
	and x.linked_control in (select id from iso_core.t_module_definition where moduleid = @sourcemoduleid)

	insert into #check (
		item
		,src
		,tgt
	)
	select
		N'94 visible / readonly / mandatory differs (desktop)'
		,0
		,count(*)
	from iso_core.t_module_process_flow sp
	join iso_core.t_module_process_flow_definition sx
	on sx.processflowid = sp.id
	join iso_core.t_module_definition sd
	on sd.id = sx.moduledefinitionid
	join iso_core.t_module_process_flow np
	on np.moduleid = @newmoduleid
	and np.phase_number = sp.phase_number
	join iso_core.t_module_definition nd
	on nd.moduleid = @newmoduleid
	and nd.idx = sd.idx
	join iso_core.t_module_process_flow_definition nx
	on nx.processflowid = np.id
	and nx.moduledefinitionid = nd.id
	where sp.moduleid = @sourcemoduleid
	and (
		isnull(sx.visible, 0) <> isnull(nx.visible, 0)
		or isnull(sx.[readonly], 0) <> isnull(nx.[readonly], 0)
		or isnull(sx.mandatory, 0) <> isnull(nx.mandatory, 0)
	)

	insert into #check (
		item
		,src
		,tgt
	)
	select
		N'95 visible / readonly / mandatory differs (mobile)'
		,0
		,count(*)
	from iso_core.t_module_process_flow sp
	join iso_core.t_mobile_process_flow_definition sx
	on sx.processflowid = sp.id
	join iso_core.t_module_definition sd
	on sd.id = sx.moduledefinitionid
	join iso_core.t_module_process_flow np
	on np.moduleid = @newmoduleid
	and np.phase_number = sp.phase_number
	join iso_core.t_module_definition nd
	on nd.moduleid = @newmoduleid
	and nd.idx = sd.idx
	join iso_core.t_mobile_process_flow_definition nx
	on nx.processflowid = np.id
	and nx.moduledefinitionid = nd.id
	where sp.moduleid = @sourcemoduleid
	and (
		isnull(sx.visible, 0) <> isnull(nx.visible, 0)
		or isnull(sx.[readonly], 0) <> isnull(nx.[readonly], 0)
		or isnull(sx.mandatory, 0) <> isnull(nx.mandatory, 0)
	)

	select
		c.item
		,c.src as [source]
		,c.tgt as [new]
		,case when c.src = c.tgt then 'OK' else 'MISMATCH' end as [status]
	from #check c
	order by c.item

	drop table #check

	return
end

-- ---------------------------------------------------------------------
-- helper tables (built from the source module)
-- ---------------------------------------------------------------------
create table #guidmap (
	n int identity(1,1) primary key
	,srcid uniqueidentifier
	,tgtid uniqueidentifier
)

create table #trigger (
	id uniqueidentifier primary key
	,trigger_number int
)

create table #pfgroup (
	id uniqueidentifier primary key
	,processflowid uniqueidentifier
	,phase_number int
	,idx int
	,ancidx int
)

create table #modattr (
	id uniqueidentifier primary key
	,att_idx int
)

insert into #trigger (
	id
	,trigger_number
)
select
	tr.id
	,row_number() over (order by tr.[order], tr.id)
from iso_core.t_module_trigger tr
where tr.moduleid = @sourcemoduleid

insert into #modattr (
	id
	,att_idx
)
select
	a.id
	,row_number() over (order by a.[order], a.id)
from iso_core.t_module_attribute a
where a.moduleid = @sourcemoduleid

insert into #pfgroup (
	id
	,processflowid
	,phase_number
	,idx
	,ancidx
)
select
	g.Id
	,g.ProcessFlowId
	,pf.phase_number
	,row_number() over (partition by g.ProcessFlowId order by g.[Order], g.Id)
	,null
from iso_core.ModuleProcessFlowGroup g
join iso_core.t_module_process_flow pf
on pf.id = g.ProcessFlowId
where pf.moduleid = @sourcemoduleid

update pg
set pg.ancidx = parent.idx
from #pfgroup pg
join iso_core.ModuleProcessFlowGroup g
on g.Id = pg.id
join #pfgroup parent
on parent.id = g.AncId

-- source -> new GUID map (pass 2 only): definition by idx, phase by phase_number, module
if @pass = 2
begin
	insert into #guidmap (
		srcid
		,tgtid
	)
	select
		sd.id
		,nd.id
	from iso_core.t_module_definition sd
	join iso_core.t_module_definition nd
	on nd.moduleid = @newmoduleid
	and nd.idx = sd.idx
	where sd.moduleid = @sourcemoduleid

	insert into #guidmap (
		srcid
		,tgtid
	)
	select
		spf.id
		,npf.id
	from iso_core.t_module_process_flow spf
	join iso_core.t_module_process_flow npf
	on npf.moduleid = @newmoduleid
	and npf.phase_number = spf.phase_number
	where spf.moduleid = @sourcemoduleid

	insert into #guidmap (
		srcid
		,tgtid
	)
	values (
		@sourcemoduleid
		,@newmoduleid
	)
end

-- ---------------------------------------------------------------------
-- build the XML
-- ---------------------------------------------------------------------
select
	@xml = (
		select
			@sessionuserid as [@sessionuserid]
			,@sessionid as [@sessionid]
			,'' as [@proxyuserid]
			,@languageid as [@languageid]
			,(
				select
					case when @pass = 2 then m.id end as [@id]
					,isnull(m.locked, 0) as [@locked]
					,isnull(m.centralmodule, 0) as [@centralmodule]
					,isnull(m.checklistmodule, 0) as [@checklistmodule]
					,m.[inherit] as [@inherit]
					,m.icon as [@icon]
					,m.icon_code as [@icon_code]
					,(
						select c.colourcode
						from iso_static.t_colour c
						where c.id = m.interface_colour
					) as [@interface_colour]
					,case when @pass = 2 then m.documentcontrol end as [@documentcontrol]
					,(
						select dc.idx
						from iso_core.t_module_definition dc
						where dc.id = m.documentcontrol
					) as [@documentcontrolidx]
					,case when @pass = 2 then m.levelcontrol end as [@levelcontrol]
					,(
						select dl.idx
						from iso_core.t_module_definition dl
						where dl.id = m.levelcontrol
					) as [@levelidx]
					,case when @pass = 2 then m.viewcontrol end as [@viewcontrol]
					,(
						select dv.idx
						from iso_core.t_module_definition dv
						where dv.id = m.viewcontrol
					) as [@viewidx]
					,case when @pass = 2 then convert(nvarchar(max), convert(binary(8), m.rv), 1) end as [@rv]
					,1 as [@row]

					-- ============================================= translation
					,(
						select
							case when @pass = 2 then mt.id end as [@id]
							,mt.languageid as [@languageid]
							,case when @pass = 1 then @newmodulename else mt.[name] end as [@name]
							,case when @pass = 2 then convert(nvarchar(max), convert(binary(8), mt.rv), 1) end as [@rv]
							,1 as [@row]
						from iso_core.t_module_translation mt
						where mt.moduleid = m.id
						for xml path('item'), type
					) as [translation]

					-- ================================================== search
					,(
						select
							case when @pass = 2 then d.id end as [@moduledefinitionid]
							,d.idx as [@idx]
							,d.search_order as [@search_order]
							,case when d.primary_search = 1 then 'True' else 'False' end as [@primary_search]
							,case when d.ismobile_search = 1 then 'True' else 'False' end as [@ismobile_search]
							,1 as [@row]
						from iso_core.t_module_definition d
						where d.moduleid = m.id
						and d.search_order is not null
						for xml path('item'), type
					) as [search]

					-- ================================================== result
					,(
						select
							m.resultcount as [@count]
							,m.maxrowheight as [@maxrowheight]
							,1 as [@row]
							,(
								select
									case when @pass = 2 then d.id end as [@moduledefinitionid]
									,d.idx as [@idx]
									,d.result_order as [@result_order]
									,d.sort_order as [@sortorder]
									,d.group_order as [@grouporder]
									,d.sort_dir as [@sortdir]
									,d.result_width as [@width]
									,d.result_alignment as [@alignment]
									,case when d.primary_result = 1 then 'True' else 'False' end as [@primary_result]
									,case when d.ismobile_result = 1 then 'True' else 'False' end as [@ismobile_result]
									,1 as [@row]
								from iso_core.t_module_definition d
								where d.moduleid = m.id
								and d.result_order is not null
								for xml path('item'), type
							) as [*]
						for xml path('result'), type
					) as [*]

					-- ===================================================== map
					-- solution map: same solutionid(s) as the source module
					,(
						select
							case when @pass = 2 then sm.id end as [@id]
							,sm.solutionid as [@solutionid]
							,case when @pass = 2 then convert(nvarchar(max), convert(binary(8), sm.rv), 1) end as [@rv]
							,1 as [@row]
						from iso_core.t_solution_map sm
						where sm.moduleid = m.id
						for xml path('item'), type
					) as [map]

					-- =============================================== definition
					,(
						select
							d.[name] as [@displayId]
							,case when @pass = 2 then d.id end as [@id]
							,d.idx as [@idx]
							,case when @pass = 2 then d.ancid end as [@ancid]
							,d.ancidx as [@ancidx]
							,d.identifier as [@identifier]
							,ct.abbreviation as [@controltype]
							,d.issystem as [@issystem]
							,d.issystem_other as [@issystem_other]
							,d.[name] as [@name]
							,d.x as [@x]
							,d.y as [@y]
							,d.z as [@z]
							,d.width as [@width]
							,d.height as [@height]
							,d.tabindex as [@tabindex]
							,d.style as [@style]
							,d.mask as [@mask]
							,d.multiline as [@multiline]
							,d.[precision] as [@precision]
							,d.scale as [@scale]
							,d.search_order as [@search_order]
							,d.group_order as [@grouporder]
							,d.time_format as [@time_format]
							,d.time_type as [@time_type]
							,d.sourceid as [@sourceid]
							,d.expand as [@expand]
							,d.multiselect as [@multiselect]
							,d.returndependants as [@returndependants]
							,d.sourcedefaulttypeid as [@sourcedefaulttypeid]
							,d.datedefaulttypeid as [@datedefaulttypeid]
							,d.basemap as [@basemap]
							,d.mapcenter.STAsText() as [@mapcenter]
							,d.zoom as [@zoom]
							,d.show_historic_data as [@show_historic_data]
							,d.custom_url as [@custom_url]
							,d.refmoduledefinitionid as [@refmoduledefinitionid]
							,d.datalabelalias as [@datalabelalias]
							,d.datalabeldisplay as [@datalabeldisplay]
							,d.datalabelhrchylevel as [@datalabelhrchylevel]
							,d.icon as [@icon]
							,d.buttonaction as [@buttonaction]
							,d.formula_js as [@formula_js]
							,d.formula_sql as [@formula_sql]
							,d.reportid as [@reportid]
							,d.fileid as [@fileid]
							,d.fileid_secondary as [@fileid_secondary]
							,d.file_thumbnail as [@file_thumbnail]
							,d.max_file_size as [@max_file_size]
							,d.taborder as [@taborder]
							,d.mobile_order as [@mobile_order]
							,d.primary_search as [@primary_search]
							,d.ismobile_search as [@ismobile_search]
							,d.primary_result as [@primary_result]
							,d.ismobile_result as [@ismobile_result]
							,d.ismobile_visible as [@ismobile_visible]
							,d.ismobile_required as [@ismobile_required]
							,d.ismobile_readonly as [@ismobile_readonly]
							,d.translatable as [@translatable]
							,d.translateauto as [@translateauto]
							,d.translatemandatory as [@translatemandatory]
							,d.render_border as [@render_border]
							,d.render_header as [@render_header]
							,d.collapsed as [@collapsed]
							,d.apply_security as [@apply_security]
							,d.MobileApplySecurity as [@MobileApplySecurity]
							,d.GroupingSourceFilter as [@GroupingSourceFilter]
							,d.MobileGroupingSourceFilter as [@MobileGroupingSourceFilter]
							,d.sharepoint_root_folder as [@sharepoint_root_folder]
							,d.search_query as [@search_query]
							,d.list_title as [@list_title]
							,d.view_title as [@view_title]
							,d.site_url as [@site_url]
							,d.folder_type as [@folder_type]
							,d.show_selected_only as [@show_selected_only]
							,d.refreshsource as [@refreshsource]
							,d.loadondemand as [@loadondemand]
							,d.LazyLoadingEnabled as [@LazyLoadingEnabled]
							,d.GenAISummaryEnabled as [@GenAISummaryEnabled]
							,d.GenAISummarySensitive as [@GenAISummarySensitive]
							,d.GenAISummarySensitiveDataType as [@GenAISummarySensitiveDataType]
							,case when @pass = 2 then convert(nvarchar(max), convert(binary(8), d.rv), 1) end as [@rv]
							,1 as [@row]

							-- per-control translations: repeated <translation> siblings directly under <item>
							,(
								select
									case when @pass = 2 then t.id end as [@id]
									,t.languageid as [@languageid]
									,d.idx as [@idx]
									,case when @pass = 2 then t.moduledefinitionid end as [@moduledefinitionid]
									,t.label as [@label]
									,t.tooltip as [@tooltip]
									,t.validation_message as [@validation_message]
									,case when @pass = 2 then convert(nvarchar(max), convert(binary(8), t.rv), 1) end as [@rv]
									,1 as [@row]

									-- pass 2: default values of the source control (same idx, same language)
									,(
										select
											d.idx as [@idx]
											,d.id as [@moduledefinitionid]
											,t.languageid as [@languageid]
											,td.[value] as [@value]
											,td.hierarchy_level as [@hierarchy_level]
											,td.datedefaulttypeid as [@datedefaulttypeid]
											,1 as [@row]
										from iso_core.t_module_definition_translation_default td
										join iso_core.t_module_definition_translation st
										on st.id = td.moduledefinitiontranslationid
										join iso_core.t_module_definition sd
										on sd.id = st.moduledefinitionid
										where @pass = 2
										and sd.moduleid = @sourcemoduleid
										and sd.idx = d.idx
										and st.languageid = t.languageid
										and td.defaultvaluetypeid = @default_value
										for xml path('default'), type
									) as [*]
								from iso_core.t_module_definition_translation t
								where t.moduledefinitionid = d.id
								for xml path('translation'), type
							) as [*]

							-- pass 2: formula control (same idx; ref by idx when inside the module)
							,(
								select
									sd.idx as [@idx]
									,case when rd.moduleid = @sourcemoduleid then rd.idx end as [@refidx]
									,case when rd.moduleid <> @sourcemoduleid then fc.refmoduledefinitionid end as [@refmoduledefinitionid]
									,1 as [@row]
								from iso_core.t_module_definition_formula_control fc
								join iso_core.t_module_definition sd
								on sd.id = fc.moduledefinitionid
								left join iso_core.t_module_definition rd
								on rd.id = fc.refmoduledefinitionid
								where @pass = 2
								and sd.moduleid = @sourcemoduleid
								and sd.idx = d.idx
								for xml path('item'), type
							) as [formulacontrol]

							-- pass 2: databinding
							,(
								select
									d.idx as [@idx]
									,b.[type] as [@type]
									,b.matchtype as [@matchtype]
									,b.[control] as [@control]
									,b.hrchylevel as [@hrchylevel]
									,b.[value] as [@value]
									,b.value2 as [@value2]
									,b.filtertype as [@filtertype]
									,b.valuefiltertype as [@valuefiltertype]
									,b.linkmin as [@linkmin]
									,b.linkmax as [@linkmax]
									,b.[order] as [@order]
									,b.operator as [@operator]
									,b.sourcemoduleinstanceid as [@sourcemoduleinstanceid]
									,b.sourcemoduledefinitionid as [@sourcemoduledefinitionid]
									,1 as [@row]
								from iso_core.t_module_definition_data_binding b
								join iso_core.t_module_definition sd
								on sd.id = b.moduledefinitionid
								where @pass = 2
								and sd.moduleid = @sourcemoduleid
								and sd.idx = d.idx
								for xml path('item'), type
							) as [databinding]

							-- pass 2: definition attribute values
							,(
								select
									d.idx as [@idx]
									,ma.att_idx as [@att_idx]
									,da.[value] as [@value]
									,1 as [@row]
								from iso_core.t_module_definition_attribute da
								join #modattr ma
								on ma.id = da.attributeid
								join iso_core.t_module_definition sd
								on sd.id = da.moduledefinitionid
								where @pass = 2
								and sd.moduleid = @sourcemoduleid
								and sd.idx = d.idx
								for xml path('item'), type
							) as [attribute]

							-- pass 2: definition property
							,(
								select
									d.idx as [@idx]
									,p.controlpropertyid as [@controlpropertyid]
									,case when rd.moduleid = @sourcemoduleid then rd.idx end as [@refidx]
									,case when rd.moduleid <> @sourcemoduleid then p.refmoduledefinitionid end as [@refmoduledefinitionid]
									,isnull(p.value_nvarchar, convert(nvarchar(36), p.value_uniqueidentifier)) as [@display]
									,1 as [@row]
								from iso_core.t_module_definition_property p
								join iso_core.t_module_definition sd
								on sd.id = p.moduledefinitionid
								left join iso_core.t_module_definition rd
								on rd.id = p.refmoduledefinitionid
								where @pass = 2
								and sd.moduleid = @sourcemoduleid
								and sd.idx = d.idx
								for xml path('item'), type
							) as [property]
						from iso_core.t_module_definition d
						left join iso_static.t_control_type ct
						on ct.id = d.controltypeid
						where d.moduleid = m.id
						for xml path('item'), type
					) as [definition]

					-- ============================================= process_flow
					,(
						select
							case when @pass = 2 then pf.id end as [@id]
							,pf.phase_number as [@number]
							,case when @pass = 2 then convert(nvarchar(max), convert(binary(8), pf.rv), 1) end as [@rv]
							,1 as [@row]

							-- phase translation, wrapped in a container
							,(
								select
									case when @pass = 2 then pt.id end as [@id]
									,case when @pass = 2 then pt.processflowid end as [@processflowid]
									,pt.languageid as [@languageid]
									,pt.[name] as [@name]
									,pt.[description] as [@description]
									,pf.phase_number as [@phase_number]
									,case when @pass = 2 then convert(nvarchar(max), convert(binary(8), pt.rv), 1) end as [@rv]
									,1 as [@row]
								from iso_core.t_module_process_flow_translation pt
								where pt.processflowid = pf.id
								for xml path('item'), type
							) as [translation]

							-- desktop phase definition: straight copy of visible / readonly / mandatory
							,(
								select
									case when @pass = 2 then pfd.id end as [@id]
									,case when @pass = 2 then pfd.processflowid end as [@processflowid]
									,case when @pass = 2 then pfd.moduledefinitionid end as [@moduledefinitionid]
									,d.idx as [@idx]
									,isnull(pfd.visible, 0) as [@visible]
									,isnull(pfd.[readonly], 0) as [@readonly]
									,isnull(pfd.mandatory, 0) as [@mandatory]
									,pf.phase_number as [@phase_number]
									,pfd.level_display_min as [@level_display_min]
									,pfd.level_display_max as [@level_display_max]
									,pfd.level_select_min as [@level_select_min]
									,pfd.level_select_max as [@level_select_max]
									,pfd.validation_regex as [@validation_regex]
									,pfd.validation_min as [@validation_min]
									,pfd.validation_max as [@validation_max]
									,pfd.validation_date as [@validation_date]
									,case when @pass = 2 then pfd.linked_control end as [@linked_control]
									,dl.idx as [@linked_controlidx]
									,case when @pass = 2 then convert(nvarchar(max), convert(binary(8), pfd.rv), 1) end as [@rv]
									,1 as [@row]
								from iso_core.t_module_process_flow_definition pfd
								join iso_core.t_module_definition d
								on d.id = pfd.moduledefinitionid
								left join iso_core.t_module_definition dl
								on dl.id = pfd.linked_control
								where pfd.processflowid = pf.id
								for xml path('item'), type
							) as [definition]

							-- mobile phase definition: straight copy
							,(
								select
									case when @pass = 2 then pfd.id end as [@id]
									,case when @pass = 2 then pfd.processflowid end as [@processflowid]
									,case when @pass = 2 then pfd.moduledefinitionid end as [@moduledefinitionid]
									,d.idx as [@idx]
									,isnull(pfd.visible, 0) as [@visible]
									,isnull(pfd.[readonly], 0) as [@readonly]
									,isnull(pfd.mandatory, 0) as [@mandatory]
									,pf.phase_number as [@phase_number]
									,pfd.level_display_min as [@level_display_min]
									,pfd.level_display_max as [@level_display_max]
									,pfd.level_select_min as [@level_select_min]
									,pfd.level_select_max as [@level_select_max]
									,pfd.validation_regex as [@validation_regex]
									,pfd.validation_min as [@validation_min]
									,pfd.validation_max as [@validation_max]
									,pfd.validation_date as [@validation_date]
									,case when @pass = 2 then pfd.linked_control end as [@linked_control]
									,dl.idx as [@linked_controlidx]
									,case when @pass = 2 then convert(nvarchar(max), convert(binary(8), pfd.rv), 1) end as [@rv]
									,1 as [@row]
								from iso_core.t_mobile_process_flow_definition pfd
								join iso_core.t_module_definition d
								on d.id = pfd.moduledefinitionid
								left join iso_core.t_module_definition dl
								on dl.id = pfd.linked_control
								where pfd.processflowid = pf.id
								for xml path('item'), type
							) as [mobile_definition]

							-- pass 2: process flow groups of the source phase (same phase_number)
							,(
								select
									g.OperatorId as [@OperatorId]
									,g.[Order] as [@Order]
									,pg.idx as [@Idx]
									,pg.ancidx as [@AncIdx]
									,pf.phase_number as [@PhaseNumber]
									,1 as [@Row]
									,(
										select
											c.ModuleDefinitionId as [@ModuleDefinitionId]
											,sd.idx as [@Idx]
											,pg.idx as [@AncIdx]
											,c.MatchTypeId as [@MatchTypeId]
											,c.[Value] as [@Value]
											,c.Value2 as [@Value2]
											,pf.phase_number as [@PhaseNumber]
											,1 as [@Row]
											,c.[Order] as [@Order]
										from iso_core.ModuleProcessFlowGroupCondition c
										left join iso_core.t_module_definition sd
										on sd.id = c.ModuleDefinitionId
										where c.ProcessFlowGroupId = g.Id
										for xml path('item'), type
									) as [ProcessFlowGroupConditions]
								from iso_core.ModuleProcessFlowGroup g
								join #pfgroup pg
								on pg.id = g.Id
								where @pass = 2
								and pg.phase_number = pf.phase_number
								for xml path('ProcessFlowGroup'), type
							) as [*]
						from iso_core.t_module_process_flow pf
						where pf.moduleid = m.id
						for xml path('phase'), type
					) as [process_flow]

					-- ================================================== trigger (pass 2)
					,(
						select
							tr.[event] as [@event]
							,tr.ismobile as [@ismobile]
							,tr.[order] as [@order]
							,1 as [@row]
							,tn.trigger_number as [@trigger_number]
							,(
								select
									sd.idx as [@idx]
									,tn.trigger_number as [@trigger_number]
									,tc.[order] as [@order]
									,1 as [@row]
								from iso_core.t_module_trigger_control tc
								join iso_core.t_module_definition sd
								on sd.id = tc.moduledefinitionid
								where tc.moduletriggerid = tr.id
								for xml path('item'), type
							) as [control]
							,(
								select
									cd.matchtype as [@matchtype]
									,cd.[control] as [@control]
									,cd.[value] as [@value]
									,cd.value2 as [@value2]
									,cd.filtertype as [@filtertype]
									,cd.valuefiltertype as [@valuefiltertype]
									,cd.operator as [@operator]
									,tn.trigger_number as [@trigger_number]
									,sd.idx as [@idx]
									,spf.phase_number as [@phase_number]
									,cd.[order] as [@order]
									,1 as [@row]
								from iso_core.t_module_trigger_condition cd
								left join iso_core.t_module_definition sd
								on sd.id = cd.moduledefinitionid
								left join iso_core.t_module_process_flow spf
								on spf.id = cd.processflowid
								where cd.moduletriggerid = tr.id
								for xml path('item'), type
							) as [condition]
							,(
								select
									ac.[type] as [@type]
									,case when rd.moduleid <> @sourcemoduleid then ac.refmoduledefinitionid end as [@refmoduledefinitionid]
									,case when rd.moduleid = @sourcemoduleid then rd.idx end as [@refidx]
									,ac.[value] as [@value]
									,ac.calctype as [@calctype]
									,ac.calcvalue as [@calcvalue]
									,ac.calcunit as [@calcunit]
									,ac.script_js as [@script_js]
									,ac.control_background_color as [@control_background_color]
									,ac.control_color as [@control_color]
									,tn.trigger_number as [@trigger_number]
									,ac.[order] as [@order]
									,1 as [@row]
								from iso_core.t_module_trigger_action ac
								left join iso_core.t_module_definition rd
								on rd.id = ac.refmoduledefinitionid
								where ac.moduletriggerid = tr.id
								for xml path('item'), type
							) as [action]
						from iso_core.t_module_trigger tr
						join #trigger tn
						on tn.id = tr.id
						where @pass = 2
						for xml path('item'), type
					) as [trigger]

					-- ================================================== module attribute (pass 2)
					,(
						select
							a.[name] as [@name]
							,ma.att_idx as [@att_idx]
							,a.[order] as [@order]
							,1 as [@row]
						from iso_core.t_module_attribute a
						join #modattr ma
						on ma.id = a.id
						where @pass = 2
						for xml path('item'), type
					) as [attribute]

				from iso_core.t_module m
				where m.id = @coremoduleid
				for xml path('item'), type
			) as [*]
		for xml path('iso'), type
	);

-- ---------------------------------------------------------------------
-- pass 2: replace every source GUID with the matching new GUID
-- ---------------------------------------------------------------------
if @pass = 2
begin
	select
		@xmltext = cast(@xml as nvarchar(max))
		,@n = 1
		,@maxn = isnull(max(n), 0)
	from #guidmap

	while @n <= @maxn
	begin
		select
			@srcid = srcid
			,@tgtid = tgtid
		from #guidmap
		where n = @n

		select
			@xmltext = replace(@xmltext collate Latin1_General_100_CI_AS, convert(nvarchar(36), @srcid), convert(nvarchar(36), @tgtid))

		select
			@n = @n + 1
	end

	select
		@xml = cast(@xmltext as xml)
end

-- ---------------------------------------------------------------------
-- debug / execute
-- ---------------------------------------------------------------------
if @debug = 1
begin
	select @xml as [xml]

	-- items found in the XML per section (compare with the source table counts)
	select
		@xml.value('count(//iso/item/definition/item)', 'int') as [definition]
		,@xml.value('count(//iso/item/definition/item/databinding/item)', 'int') as [databinding]
		,@xml.value('count(//iso/item/definition/item/formulacontrol/item)', 'int') as [formulacontrol]
		,@xml.value('count(//iso/item/definition/item/property/item)', 'int') as [property]
		,@xml.value('count(//iso/item/definition/item/attribute/item)', 'int') as [definition_attribute]
		,@xml.value('count(//iso/item/trigger/item)', 'int') as [trigger]
		,@xml.value('count(//iso/item/attribute/item)', 'int') as [module_attribute]
		,@xml.value('count(//iso/item/process_flow/phase/ProcessFlowGroup)', 'int') as [process_flow_group]
end

if @debug = 0
begin
	exec iso_core.spe_module @xml = @xml;
end
