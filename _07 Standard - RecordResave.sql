--import control Library
--Rand Refinery

declare  @xml								xml					=	N'<iso sessionuserid="B1F0CC77-9EDB-42F6-8396-215129902927" sessionid="10B64009-9D16-4DF9-9103-706F4A25697D" proxyuserid="" languageid="A50A7F35-56F8-451E-82D9-946BD9ADEDB4"></iso>'
		,@recordid_event					uniqueidentifier	--  =	'1e1878a5-a94e-429d-8f94-c8619ed84a78'	--	'1b7e2e12-7658-4624-9540-193e5e48265b'
		,@instanceid_event					uniqueIdentifier	=	'0B2C6ED4-CC58-477E-931E-7949371422D0'	--	Instance Name
		,@recordnumber						int					=	3002
;

declare	 @SessionUserId						uniqueidentifier
		,@SessionId							uniqueidentifier
		,@ProxyUserId						uniqueidentifier
		,@LanguageId						uniqueidentifier
		,@Xml_Input							xml
			
		,@tvp_Item							iso_trans.tt_spe_module_data_item
		,@tvp_Item_Data						iso_trans.tt_spe_module_data_item_data
		,@tvp_Item_Ancestor					iso_trans.tt_spe_module_data_item_ancestor
		,@tvp_Item_Checklist				iso_trans.tt_spe_module_data_item_checklist
		,@tvp_SourceId						iso_core.tt_sourceid_import	
		
		,@tvp_t_header_records				iso_trans.tt_spe_module_data_item 
		,@tvp_t_data_records				iso_trans.tt_spe_module_data_item_data
		,@tvp_t_item_ancestor				iso_trans.tt_spe_module_data_item_ancestor
			
		,@Debug								bit					
		,@AddOrEdit							bit
		,@SaveDefaults						bit
		,@SkipEvents						bit
		,@InLineEdit						bit

		,@TvpOrImport						bit
		,@BatchId							int
		
		,@DebugTime_Start					datetime
		,@DebugTime_End						datetime

		,@SkipMaterialization				bit					--	Not applicable from v4.12 onwards
		,@RebuildSource						int					--	Not applicable from v4.12 onwards

		,@getdata_control					uniqueidentifier	=	'763B9B77-A105-47D2-8AED-10F4D0E482DE'
		,@ModId_Actions						uniqueidentifier	=	'EAA35FA1-8389-4D78-B97B-797D8BB9DAD0'
		,@ModDefId_ActionsStatus			uniqueidentifier	=	'FEEDA1FF-BDED-41F2-A970-81E75BE28850'
		,@ModId_Findings					uniqueidentifier	=	'92E56296-C110-4E25-9845-4252744B5786'
		,@ModDefId_FindingsStatus			uniqueidentifier	=	'763B9B77-A105-47D2-8AED-10F4D0E482DE'
		,@SrcItem_ActionsStatus_Closed		uniqueidentifier	=	'C644FC8B-AC46-47A1-B6EF-798B6A535F06' -- C644FC8B-AC46-47A1-B6EF-798B6A535F06
		,@SrcItem_FindingsStatus_Closed		uniqueidentifier	=	'17D0C23F-39F3-4C14-8DD0-C9B92694F831' -- 17D0C23F-39F3-4C14-8DD0-C9B92694F831
	--	Use as needed
	--  ,@OperationId_Insert				uniqueidentifier	=	'0A6E43E5-F82C-47B8-954F-E75CE574243E'
 	
	--	,@StateVisibleId_Active				uniqueidentifier	=	'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
	
	--	,@UserTemplateId_LineManager		uniqueidentifier	=	'38288667-36E3-40E4-AED0-B9B6F54A7C72'	
;

drop table if exists #t_Data_Table;		
drop table if exists #t_Calculate_Row_Number;
														
/*	***	If you need to use the import proc, a Process Flow Id must be specified per record.
		If you dont specify the ProcessFlowId in #t_Data_Table, the standard code section which populates the import staging tables will 
		insert the ProcessFlowId associated with the default EDIT phase (phase number 2) for each relevant module
*/
create table #t_Data_Table
(
	 Id										int identity(1, 1)	
	,ReferenceId							uniqueIdentifier		/*	Always specify. Used to calculate RowNumber column which associates the records in the header tvp table - with the data / ancestor / checklist tvp tables which are passed into the platform proc
																		Must be unique per record to be inserted / updated
																		You can change this to e.g an integer column if a GUID is not available as a unique reference, e.g. for Data Imports																		
																	*/
	,InstanceId								uniqueIdentifier		--	Always specify. Used to calculate RowNumber column
	,ModuleId								uniqueIdentifier		--	Always specify
	,RecordId								uniqueIdentifier		--	Specify to update existing records
	,RecordNumber							int						--	Specify to update existing records
	,Dv										datetime2(3)			--	Specify to update existing records
	,ProcessFlowId							uniqueIdentifier		--	Specify custom process flow with import proc if required ***
	,ChecklistStatusId						uniqueIdentifier		--	Specify only for checklist instances					
	,RowNumber								int						--	This gets calculated in a standard code section below
	,Anc_ReferenceId						uniqueIdentifier		--	Specify if a new parent record is inserted together with a child record - Must be unique per ancestor record
	,Anc_InstanceId							uniqueIdentifier		--	Specify if a new record is inserted together with a new / under an existing parent record.
	,Anc_RecordId							uniqueIdentifier		--	Specify if a new record is inserted to an existing parent record	
	,Anc_RecordNumber						int						--	Specify if a new record is inserted to an existing parent record	
	,Anc_RowNumber							int						--	This gets set in a standard code section below
	,ModuleDefinitionId						uniqueIdentifier		--	Always specify							
	,[Value]								nvarchar(max)			--	Always spefify. Use null to clear a field	
	,HierarchyLevel							int						--	Specify only for dropdowns and checkboxlists
	,HyperlinkTitle							nvarchar(max)			--	Specify only for uploading attachments	
	,LanguageId								uniqueIdentifier		--	Specify only for translatable fields
);

create table #t_Calculate_Row_Number
(
	 ReferenceId							uniqueIdentifier								
	,InstanceId								uniqueIdentifier
	,CalculateRowNumber						int
);
/*	=============================================================================================================================================================
															Standard Variable & Table Declarations - END
	=============================================================================================================================================================	*/


/*	=============================================================================================================================================================
	MODIFY:																EVENT CONFIG - START
	=============================================================================================================================================================	*/
select	 @Debug								=	0	--	0 = Execute Code						| 1 = Debug Code (will not execute core proc)

		,@SaveDefaults						=	0	--	1 = Auto-add fields with default values	| 0 = Manually populate fields which have default values assigned
		,@SkipEvents						=	0	--	1 = Additional events are not triggered	| 0 = Trigger additional events
		,@TvpOrImport						=	0	--	0 = Use standard TVP proc				| 1 = Use Import proc
		
	/*	Set @InLineEdit = 1 only under the following two conditions:
		1)	this SQL event runs on a sub-module and can be triggered from its parent module via in-line edits in the sub-module table 
		2)	this SQL event updates a field on the parent record. 
		
		This will set columns eventinstanceid and eventrecordid	= null in the tvp / import header table so that the front-end will refresh the parent record
		on save of the sub-module record																															*/			
		,@InLineEdit						=	0	--	0 = No inline edit						| 1 = In-line edit


		-- Source rebuild options - Not applicable for v4.12 onwards	-----------------------------------------------------------------------------------------
		,@SkipMaterialization				=	0	--	1 = Don't rebuild data sources			| 0 = Rebuilds data sources as TVP or Import proc is fired
																																						  
		,@RebuildSource						=	0	--	If 1 and @SkipMaterialization = 1, then will build the sources separately
													--	If 2 and @SkipMaterialization = 1, then will build the sources from a schedule event/job		  
		---------------------------------------------------------------------------------------------------------------------------------------------------------
		,@DebugTime_Start					=	getdate()
;


if	@TvpOrImport = 1
begin
	select	@BatchId						=	isnull	(	(	select	max(i.batchid) 
																from	iso_trans.t_import_item	i
															), 0
														) + 1
	print	concat('BatchId - ', @BatchId)
end
;
--print @batchid
--return;
set @batchid=1
/*	=============================================================================================================================================================
	MODIFY:																Event Config - END
	=============================================================================================================================================================	*/


/*	=============================================================================================================================================================
	STANDARD:													GET USER AND LANGUAGE INFO - START
	=============================================================================================================================================================	*/
--	Shred Xml passed to the event by the platform to get user info required for the platform proc
select	 @SessionUserId					=	(	select	f.[value]
												from	iso_core.fn_inline_xpath_uuid(x.d.[value](N'@sessionuserid',	N'nvarchar(max)')) f
											) 
		,@SessionId						=	(	select	f.[value]
												from	iso_core.fn_inline_xpath_uuid(x.d.[value](N'@sessionid',		N'nvarchar(max)')) f
											)
		,@ProxyUserId					=	(	select	f.[value]
												from	iso_core.fn_inline_xpath_uuid(x.d.[value](N'@proxyuserid',		N'nvarchar(max)')) f
											)
from	@xml.nodes(N'//iso') x(d)
;

--	Shred Xml passed to the event by the platform to get the LanguageId. If not found, use the default language of the user
select	@LanguageId						=	isnull	(	(	select	top 1 
																	(	select f.value 
																		from iso_core.fn_inline_xpath_uuid(x.d.value(N'@languageid', N'nvarchar(max)')) f
																	)
															from	@xml.nodes(N'//iso') x(d)
														)
														,(	select	l.languageid
															from	iso_core.fn_inline_language(@SessionUserId) l 
														)
													)
;	
/*	=============================================================================================================================================================
	STANDARD:													Get User And Language Info - END
	=============================================================================================================================================================	*/


/*	=============================================================================================================================================================
	MODIFY:													CUSTOM VARIABLE & TABLE DECLARATIONS - START
	=============================================================================================================================================================	*/

/*	List the relevant module instance hierarchies involved in this SQL event here
	-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------
	Hierarchy			ModuleInstanceID						InstanceName						ModuleID								ModuleName
	-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------

	-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------


 													Abbreviations or Acronyms used for module instances
													---------------------------------------------------
													Acronym		Module Instance
													---------------------------------------------------
													<acr>		

													---------------------------------------------------
*/

--declare	 --	Add / Remove variables or sections as needed

		------------------------------------------------------------------------------------------------------------------
		--											Module / Instance Variables	
		------------------------------------------------------------------------------------------------------------------


		------------------------------------------------------------------------------------------------------------------
		--											Module Definition Variables
		------------------------------------------------------------------------------------------------------------------

------INSERTING TO DATATABLE IN ORDER TO RESAVE----------------------------
---------------------------------------------------------------------------

insert into #t_Data_Table
(
	 ReferenceId
	,InstanceId
	,ModuleId
	,RecordId
	,RecordNumber
	,Dv
	,RowNumber
	,Anc_ReferenceId
	,Anc_InstanceId
	,Anc_RecordId
	,Anc_RecordNumber
	,Anc_RowNumber
	,ModuleDefinitionId
	,[Value]
	,HierarchyLevel
)
select -- distinct
	m.id,
	m.instanceid,
	m.moduleid,
	m.id,
	m.recordnumber,
	m.dv,
	m.recordnumber,
	null,
	null,
	null,
	null,
	null,
	md.moduledefinitionid,
	--@SrcItem_ActionsStatus_Closed,
	@SrcItem_FindingsStatus_Closed,
	null
from 
	iso_trans.t_module				m
--left join 
--	iso_trans.t_module_data			md			on	m.id					=	md.recordid 
--												and md.moduledefinitionid	=	@ModDefId_ActionsStatus
left join 
	iso_trans.t_module_data			md			on	m.id					=	md.recordid 
												and md.moduledefinitionid	=	@ModDefId_FindingsStatus
--inner join 
--	iso_trans.t_module_ancestor		ma	on	m.id					=	ma.recordid
where 
	m.instanceid	=	@instanceid_event
and 
	m.moduleid		=	@ModId_Findings
--and 
--	m.moduleid		=	@ModId_Actions
and 
	m.recordnumber	=	@recordnumber	-- PUT THIS BACK WHEN TESTING FOR ONE RECORD

--select * from #t_Data_Table
--return;

------INSERTING TO DATATABLE IN ORDER TO RESAVE-END------------------------
---------------------------------------------------------------------------
	
if	(	select	count(1)
		from	#t_Data_Table
	) = 0
begin
	return;
end
else
begin
	insert into #t_Calculate_Row_Number
	select	 dt.ReferenceId
			,dt.InstanceId
			,dense_rank() over (order by dt.InstanceId, dt.ReferenceId)	as	CalculateRowNumber
	from	#t_Data_Table	dt
	where	dt.RowNumber	is null
	group by
			 dt.ReferenceId
			,dt.InstanceId
	;		

	update	dt
	set		dt.RowNumber				=		cr.CalculateRowNumber
	from	#t_Data_Table				dt
	inner join
			#t_Calculate_Row_Number		cr
	on		cr.InstanceId				=		dt.InstanceId
	and		cr.ReferenceId				=		dt.ReferenceId
	;
			
	update	dt
	set		dt.Anc_RowNumber			=		cr.CalculateRowNumber
	from	#t_Data_Table				dt
	inner join
			#t_Calculate_Row_Number		cr
	on		cr.InstanceId				=		dt.Anc_InstanceId
	and		cr.ReferenceId				=		dt.Anc_ReferenceId
	where	dt.Anc_RecordId				is		null
	and		dt.Anc_ReferenceId			is not	null
	;
	
	if	@Debug	=	1
	begin
		select	'#t_Data_Table - After Row Calc'	as	[Table]
				,*
		from	#t_Data_Table;
	end

	set @DebugTime_End = getdate();
	
	print concat('After Row Number Calculation - ', datediff(millisecond, @DebugTime_Start, @DebugTime_End));
end
--	if (select count(1) from #t_Data_Table) <> 0



if	@TvpOrImport = 0
begin
delete from @tvp_Item
	insert into @tvp_Item
	(
			 id
			,moduleid
			,instanceid
			,processflowid
			,recordnumber
			,dv
			,[row]
			,skipevent
			,eventinstanceid
			,eventrecordid
			,checkliststatusid
	)
	select	distinct
			 dt.RecordId								as	id
			,dt.ModuleId								as	moduleid
			,dt.InstanceId								as	instanceid
			,null										as	processflowid
			,dt.RecordNumber							as	recordnumber
			,dt.Dv										as	dv
			,dt.RowNumber								as	[row]
			,@SkipEvents								as	skipevent

			,@instanceid_event/*case @InLineEdit
				when 0	then	@instanceid_event
						else	null
			 end*/										as	eventinstanceid
			
			,dt.recordid								-- @recordid_event
			/*case @InLineEdit
				when 0	then	@recordid_event
						else	null
			 end*/										as	eventrecordid
			
			,dt.ChecklistStatusId						as	checkliststatusid
	from	#t_Data_Table								dt
	;
	--return;
	delete from @tvp_item_data
	insert into @tvp_Item_Data
	(
			 id
			,moduledefinitionid
			,identifier
			,isurl
			,hyperlink_title
			,[value]
			,hierarchy_level
			,languageid
			,[row]
	)
	select	 null										as	id
			,dt.ModuleDefinitionId						as	moduledefinitionid
			,mdt.label									as	identifier
			,0											as	isurl
			,dt.HyperlinkTitle							as	hyperlink_title
			,dt.[Value]									as	[value]
			,dt.HierarchyLevel							as	hierarchy_level
			,dt.LanguageId								as	languageid
			,dt.RowNumber								as	[row]
	from	#t_Data_Table								dt
	left join
			iso_core.t_module_definition_translation	mdt
	on		mdt.moduledefinitionid						=	dt.ModuleDefinitionId
	and		mdt.languageid								=	@LanguageId
	;
	delete from @tvp_Item_Ancestor
	insert into @tvp_Item_Ancestor
	(
			 id
			,anc_instanceid
			,anc_recordid
			,anc_recordnumber
			,anc_questionid
			,[row]
			,anc_row
	)
	select	distinct
			 null										as	id
			,dt.Anc_InstanceId							as	anc_instanceid
			,dt.Anc_RecordId							as	anc_recordid
			,dt.Anc_RecordNumber						as	anc_recordnumber
			,null										as	anc_questionid
			,dt.RowNumber								as	[row]
			,dt.Anc_RowNumber							as	anc_row
	from	#t_Data_Table								dt
	where	dt.Anc_InstanceId							is not null
	;

/*	insert into @tvp_Item_Checklist 
	(
			 id
			,recordid
			,checklistquestionid
			,checklistsupportinfoid
			,moduledefinitionid
			,isurl
			,hyperlink_title
			,fileid
			,fileid_secondary
			,[value]
			,hierarchy_level
			,languageid
			,[row]
	)
*/ 

	
	
if	@Debug		=	1 
begin
	
	select * from @tvp_Item
	select * from @tvp_item_data order by identifier 
	return
end;

-----------------------------------------------------------------------------------------------------------------------------------------------------------------

	set @DebugTime_End = getdate();
	
	print concat('After Table Variable Inserts - ', datediff(millisecond, @DebugTime_Start, @DebugTime_End));

	--	Sanity Checks START	-------------------------------------------------------------------------------------------------------------------------------------
	if		@InLineEdit								=	0
	and	(	select		count(1)
			from		@tvp_item					i
			where		i.eventinstanceid			is	null
			or			i.eventrecordid				is	null
		)											>	0
	begin
		;throw 50001, 'Event InstanceId or EventRecordId has not been populated in the tvp header table', 1;
		return;		
	end

	--select * from @tvp_item_data order by identifier 
	--return;

	if	(	select	count(1)

			from	(	select	row_number() over (partition by id.[row], id.moduledefinitionid order by id.[row]) as RowNumber

						from 	@tvp_Item_Data					id
						inner join
								iso_core.t_module_definition	md
						on		md.id							=	id.moduledefinitionid
						and		isnull(md.multiselect,	0)		=	0
						and		isnull(md.translatable,	0)		=	0
					)	a
			where		a.RowNumber								>	1
		)														>	0
	begin
		;throw 50004, 'There is a duplicate RowNumber / ModuleDefinitionId combination for a single-select non-translatable field in the tvp data table', 1;
		return;	
	end
	--	Sanity Checks END	-------------------------------------------------------------------------------------------------------------------------------------
end	
--	if	@TvpOrImport = 0

if	@TvpOrImport = 1
begin
	insert into iso_trans.t_import_item
	(
			 batchid
			,processflowid
			,id
			,moduleid
			,instanceid
			,recordnumber
			,dv
			,[row]
			,skipevent
			,eventinstanceid
			,eventrecordid
			,checkliststatusid
	)
	select	distinct
			 @BatchId									as	batchid
			,isnull(dt.ProcessFlowId, pf.id)			as	processflowid		--	You have to specify process flow when using import proc
			,dt.RecordId								as	id
			,dt.ModuleId								as	moduleid
			,dt.InstanceId								as	instanceid
			,isnull(dt.RecordNumber, 0)					as	recordnumber
			,dt.Dv										as	dv
			,dt.RowNumber								as	[row]
			,null										as	skipevent
			
			,case @InLineEdit
				when 0	then	@instanceid_event
						else	null
			 end										as	eventinstanceid
			
			,case @InLineEdit
				when 0	then	dt.RecordId				-- @recordid_event
						else	null
			 end										as	eventrecordid

			,dt.ChecklistStatusId						as	checkliststatusid
	from	#t_Data_Table								dt
	inner join
			iso_core.t_module_process_flow				pf
	on		pf.moduleid									=	dt.moduleid
	and		pf.phase_number								=	2					--	Default process flow per module
	;	

	insert into iso_trans.t_import_item_data 
	(
			 batchid
			,id
			,moduledefinitionid
			,identifier
			,isurl
			,hyperlink_title
			,[value]
			,hierarchy_level
			,languageid
			,[row]
	)
	select	 @BatchId									as	batchid			
			,null										as	id
			,dt.ModuleDefinitionId						as	moduledefinitionid
			,mdt.label									as	identifier
			,0											as	isurl
			,dt.HyperlinkTitle							as	hyperlink_title
			,dt.[value]									as	[value]
			,dt.HierarchyLevel							as	hierarchy_level
			,dt.LanguageId								as	languageid
			,dt.RowNumber								as	[row]
	from	#t_Data_Table								dt
	inner join
			iso_core.t_module_definition_translation	mdt
	on		mdt.moduledefinitionid						=	dt.ModuleDefinitionId
	and		mdt.languageid								=	@LanguageId
	;
		
	insert into iso_trans.t_import_item_ancestor 
	(
			 batchid
			,id
			,anc_instanceid
			,anc_recordid
			,anc_recordnumber
			,anc_questionid
			,[row]
			,anc_row
	)
	select	distinct
			 @BatchId									as	batchid
			,null										as	id
			,dt.Anc_InstanceId							as	anc_instanceid
			,dt.Anc_RecordId							as	anc_recordid
			,dt.Anc_RecordNumber						as	anc_recordnumber
			,null										as	anc_questionid
			,dt.RowNumber								as	[row]
			,dt.Anc_RowNumber							as	anc_row
	from	#t_Data_Table								dt
	where	dt.Anc_InstanceId							is not null 
	;
	
	set @DebugTime_End = getdate();
	
	print concat('After Table Import Inserts - ', datediff(millisecond, @DebugTime_Start, @DebugTime_End));

	
	
	--	Sanity Checks START	-------------------------------------------------------------------------------------------------------------------------------------
	

	if	(	select	count(1)
			from	iso_trans.t_import_item			i
			inner join
					iso_core.t_module				m
			on		m.id							=	i.moduleid
			and		isnull(m.checklistmodule, 0)	=	1
			where	i.checkliststatusid				is	null
		)											>	0
	begin
		;throw 50002, 'ChecklistStatusId has not been specified for a checklist module in the import header table', 1;
		return;		
	end

	if	(	select	count(1)
			from 	iso_trans.t_import_item_data	id
			inner join
					iso_core.t_module_definition	md
			on		md.id							=	id.moduledefinitionid
			and		md.translatable					=	1
			and		id.languageid					is	null
		)											>	0
	begin
		;throw 50003, 'LanguageId has not been specified for a translatable field in the import data table', 1;
		return;		
	end

	if	(	select	count(1)

			from	(	select	row_number() over (partition by id.[row], id.moduledefinitionid order by id.[row]) as RowNumber

						from 	iso_trans.t_import_item_data	id
						inner join
								iso_core.t_module_definition	md
						on		md.id							=	id.moduledefinitionid
						and		isnull(md.multiselect,	0)		=	0
						and		isnull(md.translatable,	0)		=	0
					)	a
			where		a.RowNumber								>	1
		)														>	0
	begin
		--;throw 50004, 'There is a duplicate RowNumber / ModuleDefinitionId combination for a single-select non-translatable field in the import data table', 1;
		--return;
		print 'a'		
	end
	--	Sanity Checks END	-------------------------------------------------------------------------------------------------------------------------------------
end


if	(	select	count(1)
		from	@tvp_Item
	) > 0
or	(	select	count(1)
		from	iso_trans.t_import_item	i
		where	i.batchid				=	@BatchId
	) > 0
begin													
	if	@Debug = 1
	begin
		if	@TvpOrImport = 0
		begin
			select * from @tvp_Item;
			select * from @tvp_Item_Data;
			select * from @tvp_Item_Ancestor;
		--	select * from @tvp_Item_Checklist;

			select	@Xml_Input	=
			(
				select	 @SessionUserId											as	N'@sessionuserid'
						,@SessionId												as	N'@sessionid'
						,isnull(cast(@ProxyUserId as nvarchar(100)), '')		as	N'@proxyuserid'
						,@LanguageId											as	N'@languageid'
						,(
							select	 h.id										as	N'@id'
									,h.moduleid									as	N'@moduleid'
									,h.instanceid								as	N'@instanceid'
									,h.processflowid							as	N'@processflowid'
									,h.recordnumber								as	N'@recordnumber'
									,h.dv										as	N'@dv'
									,h.skipevent								as	N'@skipevent'
									,h.eventinstanceid							as	N'@eventinstanceid'
									,h.eventrecordid							as	N'@eventrecordid'
									,h.checkliststatusid						as	N'@checkliststatusid'
									,h.[row]									as	N'@row'
									,(
										select
										(
											select	distinct
													 d.id						as	N'@id'
													,d.moduledefinitionid		as	N'@moduledefinitionid'
													,d.identifier				as	N'@identifier'
													,d.languageid				as	N'@languageid'
													,d.[value]					as	N'@value'
													,d.hierarchy_level			as	N'@hierarchy_level'
													,d.isurl					as	N'@isurl'
													,d.[row]					as	N'@row'
													,d.fileid					as	N'@fileid'
													,d.fileid_secondary			as	N'@fileid_secondary'
													,d.hyperlink_title			as	N'@hyperlink_title'
											from	@tvp_Item_Data				d
											where	d.[row]						=	h.[row]
											
											for xml path(N'item'), type
										)
										for xml path(N'data'), type
									)
									,(
										select
										(
											select	 anc.id						as	N'@id'
													,anc.anc_instanceid			as	N'@instanceid'
													,anc.anc_recordid			as	N'@recordid'
													,anc.anc_recordnumber		as	N'@recordnumber'
													,anc.anc_questionid			as	N'@anc_questionid'
													,anc.[row]					as	N'@row'
													,anc.anc_row				as	N'@anc_row'
											from	@tvp_Item_Ancestor			anc
											where	anc.[row]					=	h.[row]
											
											for xml path(N'item'), type
										)
										for xml path(N'ancestor'), type
									)
							from 	@tvp_Item  h
							
							for xml path(N'item'), type
						)
				for xml path(N'iso'), type
			)
			option (recompile)
			;

			select @Xml_Input;
		end	
		--	if	@TvpOrImport = 0

		if @TvpOrImport = 1
		begin
			select * from iso_trans.t_import_item			where batchid	=	@BatchId;
			select * from iso_trans.t_import_item_data		where batchid	=	@BatchId;
			select * from iso_trans.t_import_item_ancestor	where batchid	=	@BatchId;
		--	select * from iso_trans.t_import_item_checklist	where batchid	=	@BatchId;

			delete from iso_trans.t_import_item				where batchid	=	@BatchId;
			delete from iso_trans.t_import_item_data		where batchid	=	@BatchId;
			delete from iso_trans.t_import_item_ancestor	where batchid	=	@BatchId;
		--	delete from iso_trans.t_import_item_checklist	where batchid	=	@BatchId;
		end		
	end
	--	if	@Debug = 1
	else
	begin
	--	@Debug = 0
		
		if @TvpOrImport = 0
		begin	
		print '0'
			exec iso_trans.spe_module_data_tvp
				 @input_sessionuserid	=	@SessionUserId
				,@input_sessionid		=	@SessionId
				,@input_proxyuserid		=	@ProxyUserId
				,@input_languageid		=	@LanguageId
				,@skip_materialization	=	@SkipMaterialization
				,@save_defaults			=	@SaveDefaults
				,@tvp_item				=	@tvp_Item
				,@tvp_item_data			=	@tvp_Item_Data
				,@tvp_item_ancestor		=	@tvp_Item_Ancestor
				,@tvp_item_checklist	=	@tvp_Item_Checklist
			;		
		end
				
		if @TvpOrImport = 1
		begin	
		print '1'
			exec iso_trans.spe_module_data_import
				 @input_sessionuserid	=	@SessionUserId
				,@input_sessionid		=	@SessionId
				,@input_proxyuserid		=	@ProxyUserId
				,@input_languageid		=	@LanguageId					
				,@skip_materialization	=	@SkipMaterialization
				,@skip_events			=	@SkipEvents
				,@skip_notifications	=	0
				,@batchid				=	@BatchId
			;
			
			delete from iso_trans.t_import_item				where batchid	=	@BatchId;
			delete from iso_trans.t_import_item_data		where batchid	=	@BatchId;
			delete from iso_trans.t_import_item_ancestor	where batchid	=	@BatchId;
			delete from iso_trans.t_import_item_checklist	where batchid	=	@BatchId;		
				
		end
				
		set @DebugTime_End = getdate();
		
		print concat('After Plaform Proc - ', datediff(millisecond, @DebugTime_Start, @DebugTime_End));

		--	Rebuild Data Sources after all transactions have been processed
		if	@SkipMaterialization	=	1
		and @RebuildSource			=	1
		begin
			insert into @tvp_SourceId
			(
					 id
					,resetall
            )
            select	 s.sourceid					as	id
					,0							as	resetall
            from	@tvp_Item					i
			inner join
					iso_core.t_source_module	s
			on		s.moduleid					=	i.moduleid	
			and		s.moduleinstanceid 			=	i.instanceid
            group by
					s.sourceid 
			;

			exec iso_core.spe_source_item_import 
				@tvp_sourceid	=	@tvp_SourceId
			;
		end

		--	Rebuild Data Sources from a Scheduled Event / Scheduled Job
		if	@SkipMaterialization	=	1
		and	@RebuildSource			=	2
		begin
			--insert into	iso_bespoke.t_Source_Rebuild
			--(
			--	 SourceId
			--	,ResetAll
			--)
            select	 s.sourceid						as	SourceId
					,0								as	ResetAll
            from	@tvp_Item						i
			inner join
					iso_core.t_source_module		s
			on		s.moduleid						=	i.moduleid
			and		s.moduleinstanceid				=	i.instanceid
            group by
					s.sourceid 
			--except
			--select	 sr.SourceId
			--		,sr.ResetAll
			--from	iso_bespoke.t_Source_Rebuild	sr
			--;
		end
		
		set @DebugTime_End = getdate();
		
		print concat('End - ', datediff(millisecond, @DebugTime_Start, @DebugTime_End));

	end
	--	@Debug = 0
end

delete from iso_trans.t_import_item				where batchid	=	@BatchId;
delete from iso_trans.t_import_item_data		where batchid	=	@BatchId;
delete from iso_trans.t_import_item_ancestor	where batchid	=	@BatchId;
delete from iso_trans.t_import_item_checklist	where batchid	=	@BatchId;		
			