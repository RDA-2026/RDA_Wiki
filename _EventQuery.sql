Task name: 			AfterAddEdit - Approval and Update Assessment Date and Status
Task type: 			Server script
Event: 				Edit, Add
Run script: 		After
Apply to:			All module instances of the same type

/*	-- EVENT INFO
=================================================================================================================================================================
Created by						:	Simon Hartinger
Event name						:	AfterAddEdit - Approval and Update Action Due Date and Action Status

Trigger type					:	AddEdit
Run script						:	After

Module instance					:	All Action Date Change Log Instances
Function						:	Update the parent Action Due Date with the New Due Date specified by the user
									If the parent Action is currently Overdue, update the Action Status to In Progress

Operating parameters			:	
Date created					:	21-07-2020
Current application version		:	4.14.2

Supporting documents			:	<Sharepoint link to the functional design specification document>
Azure DevOps location			:	<URL>


Modification History:
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date	| App Version	| Modified By		| Edit No	|	Reason for update	|	Summary
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
2021-03-12		4.16.6.1	  Craig Christie		1	  		FDS Updates 4.16.6.1	Additional Approval and Action Updates											
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
													2	  						
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
													3	  						
=================================================================================================================================================================
*/

/*														=========================================
													 			SQL EVENT SCRIPT TEMPLATE
														=========================================

							----------------------------------------------------------------------------------------
							Look for the "MODIFY:" keyword which shows the sections in which to add your custom code
							----------------------------------------------------------------------------------------

	The following variables will be passed through by the platform, therefore they are not declared inside this script.

	These variables need to be declared temporarily during development / testing / debugging to simulate the platform's behaviour.

			 @recordid_event					uniqueidentifier	=	Id of the record which triggered the event
			,@instanceid_event					uniqueidentifier	=	Id of the instance in which the record which triggered the event resides
			,@xml								xml					=	xml containing user / language info of the user that triggered the event


	=============================================================================================================================================================	*/
	/*						Comment in THIS line during development / testing / debugging	|	Comment out when deploying the script
--	=============================================================================================================================================================


/*	=============================================================================================================================================================
	STANDARD:										DEVELOPMENT / TESTING VARIABLE DECLARATIONS & ASSIGNMENTS - START
	=============================================================================================================================================================	*/
	declare  @xml							xml
			,@recordid_event				uniqueidentifier
			,@instanceid_event				uniqueIdentifier	=	'31197683-A238-4F11-8904-980F22EE49C8'	--	Extension Log
			,@RecordNumber_Test				int					=	20

			,@SessionUserId_Test			uniqueIdentifier	
			,@SessionId_Test				uniqueIdentifier
			,@LanguageId_Test				uniqueIdentifier	=	'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'	--	English
			,@StateVisibleId_Active			uniqueidentifier	=	'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
	;

	-- Get @SessionUserId and @SessionId for an active super user
	select	 top 1
			 @SessionUserId_Test		=	u.id
			,@SessionId_Test			=	s.id
	from	iso_core.t_user				u 
	inner join
			iso_core.t_user_account		ua
	on		ua.userid					=	u.id
	and		ua.super					=	1
	inner join
			iso_core.t_login			l
	on		l.userid					=	u.id
	inner join
			iso_core.t_session			s
	on		s.loginid					=	l.id
	where	u.state_visible_id			=	@StateVisibleId_Active
	order by
			s.rv desc
	;

	select	 @recordid_event			=	(	select	id
												from	iso_trans.t_module	m 
												where	m.instanceid		=	@instanceid_event 
												and		m.recordnumber		=	@RecordNumber_Test
											)
			,@xml						=	concat(N'<iso sessionuserid="', @SessionUserId_Test, '" sessionid="', @SessionId_Test, '" proxyuserid="" languageid="', @LanguageId_Test,'"></iso>')
	;


--	=============================================================================================================================================================
--	STANDARD:										Development / Testing Variable Declarations & Assignments - END
--	=============================================================================================================================================================	*/


/*	=============================================================================================================================================================
	STANDARD:												STANDARD VARIABLE & TABLE DECLARATIONS - START
	=============================================================================================================================================================	*/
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
			
		,@Debug								bit
		,@LogEventActivity					bit
		,@AddOrEdit							bit					--1 = Add; 0 = Edit
		,@SaveDefaults						bit
		
		,@SkipEvents						bit
		,@SkipMaterialization				bit
		
		,@TvpOrImport						bit
		,@BatchId							int
		
		,@DebugTime_Start					datetime
		,@DebugTime_End						datetime

		,@OperationId_Insert				uniqueidentifier	=	'AF0A6A0E-1335-4E5C-A9E0-9321999FF9B8'		

	--	Use as needed
	--	,@OperationId_Insert				uniqueidentifier	=	'AF0A6A0E-1335-4E5C-A9E0-9321999FF9B8'
	--	,@StateVisibleId_Active				uniqueidentifier	=	'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
	--	,@UserTemplateId_LineManager		uniqueidentifier	=	'38288667-36E3-40E4-AED0-B9B6F54A7C72'	
;

drop table if exists #t_Data_Table;		
drop table if exists #t_Calculate_Row_Number;
														
/*	***	If you need to use the import proc, a process flow id must be specified per record.
		The standard code section further below uses the Id associated with the default phase number 2 per module
		If you need to specify a custom process flow id, depending on the record status, add a ProcessFlowId column to #t_Data_Table 
		and modify the standard code section to use this column instead of the default	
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
--	,ProcessFlowId							uniqueIdentifier		--	Specify custom process flow with import proc if required ***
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
	,SkipEvents								bit						--	Used to override the global skipevent flag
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
select	 @Debug								=	0	--	0 = Execute Code									|	1 = Debug Code (will not execute core proc)
		,@LogEventActivity					=	0	--	1 = Log activity in iso_besoke.t_SQL_Event_Logger	|	0 = Don't log activity
		,@SaveDefaults						=	0	--	1 = Auto-add fields with default values				|	0 = Manually populate fields which have default values assigned
		,@SkipEvents						=	1	--	1 = Additional events are not triggered				|	0 = Trigger additional events
		,@TvpOrImport						=	0	--	0 = Use standard TVP proc							|	1 = Use Import proc
		
		
		-- Source rebuild options are no longer applicable for v.4.12 onwards	--------------------------------------------------------------------------

		,@SkipMaterialization				=	0	--	1 = Don't rebuild data sources			| 0 = Rebuilds data sources as TVP or Import proc is fired		  
		--------------------------------------------------------------------------------------------------------------------------------------------------
	
		,@DebugTime_Start					=	getdate()
;

if	@LogEventActivity	=	1
begin
	exec iso_bespoke.sp_SQL_Event_Logger
		 @EventName		=	'AfterAdd - Update Action Due Date and Action Status'
		,@Position		=	'Start'
	;
end

if	@TvpOrImport		=	1
begin
	select	@BatchId						=	isnull	(	(	select	max(batchid) 
																from	iso_trans.t_import_item
															), 0
														) + 1
	;
	print	concat('BatchId - ', @BatchId);
end
;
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
													act			<Parent Actions Instance>
													dcl			Date Change Log
													---------------------------------------------------
*/

declare	 --	Add / Remove variables or sections as needed

		------------------------------------------------------------------------------------------------------------------
		--												Module / Instance Variables	
		------------------------------------------------------------------------------------------------------------------
		 @InstanceID_el										uniqueidentifier	=	@instanceid_event
		,@ModuleId_el										uniqueidentifier	=	'8603C0F5-4A98-4F03-9CFA-19190F618C4D'	--	Extension Log
		,@RecordID_el										uniqueidentifier	=	@recordid_event
		,@RecordNumber_el									int
		,@DV_el												datetime2(3)		

		,@InstanceId_csa									uniqueidentifier	=	'00560CAD-22C2-46EA-BE7B-F5CE060EC9BF'
		,@ModuleID_csa										uniqueidentifier	=	'49A220B0-A10D-4348-A371-E3AF5F34D182'	--	Control Self Assessment	
		,@RecordId_csa										uniqueidentifier	

		------------------------------------------------------------------------------------------------------------------
		--												Module Definition Variables
		------------------------------------------------------------------------------------------------------------------
		,@ModDefId_csa_el_ApproveRejctRequest				uniqueidentifier	=	'DC488360-B5FB-487E-9541-DC43E30C757F'	--	dropdown SourceID: B92138E4-FEA6-463E-9DEC-66245922E6D4 Source Name: Approve/reject request	Source Type: user_defined_source
		,@ModDefDate_csa_el_NewDueDate						uniqueidentifier	=	'FA7A4574-6BF8-4082-9025-1295707CA9F5'	--  calendar SourceID: 5FB7C5C9-4D52-4D96-91FC-8880CAFAC8E2	Source Name: New Due Date			Source Type: datetime
		,@ModDefId_csa_Status								uniqueidentifier	=	'37A7D07C-CB5B-4F7E-AD66-0A699173C664'	--	calendar SourceID: 37A7D07C-CB5B-4F7E-AD66-0A699173C664 Source Name: Status					Source Type: user_defined_source 
		,@ModDefDate_csa_AssessmentDate						uniqueidentifier	=	'0E4038FB-604F-430F-8F15-84C5F8D988EF'	--	calendar SourceID: 0E4038FB-604F-430F-8F15-84C5F8D988EF Source Name: Assessment Date		Source Type: datetime
		------------------------------------------------------------------------------------------------------------------
		--												User-defined Source Item Variables
		------------------------------------------------------------------------------------------------------------------		
		,@SrcItemId_ApproveRejectRequest_Approved			uniqueidentifier	=	'184e563d-9eaa-471e-8680-f5b7fa1fd172'	--	Approved
		,@SrcItemId_ApproveRejectRequest_Rejected			uniqueidentifier	=	'7D946BB8-B6BD-454A-B72D-F661ED4A7C1E'	--	Rejected		
		,@SrcItemId_Status_In_progress						uniqueidentifier	=	'1c60be44-f59f-436c-8ee7-c9daa28240ef'  --  In progress
		,@SrcItemId_Status_Completed						uniqueidentifier	=	'16aa603c-af3f-4446-9e63-e405bf4621fa'  --  Completed
		,@SrcItemId_Status_Expired							uniqueidentifier	=	'1453e118-b858-4d81-8889-9a47fe538dd6'  --  Expired
		,@SrcItemId_Status_Scheduled						uniqueidentifier	=	'2dbd5f40-551e-4d81-92ee-9fc6857b91d3'  --  Scheduled			
		------------------------------------------------------------------------------------------------------------------
		--												Data Field Variables / Other
		------------------------------------------------------------------------------------------------------------------
		,@id_csa_el_ApproveorReject							uniqueidentifier
		,@date_csa_el_NewDueDate							datetime2(3)	
/*	=============================================================================================================================================================
															Custom Variable & Table Declarations - END
	=============================================================================================================================================================	*/


/*	=============================================================================================================================================================
	MODIFY:													ADD YOUR EVENT CODE HERE - START						
	=============================================================================================================================================================	*/
	--	Determine whether this is a new or an existing record
	select  @AddOrEdit						=		cast(isnull(count(m.id), 0) as bit)
	from 	iso_trans.t_module				m
	join	iso_trans.t_module_audit		ma
	on		ma.id							=		m.id
	and		ma.dv							=		m.dv
	and		ma.operationid					=		@OperationId_Insert
	where	m.id							=		@RecordID_el				--	@recordid_event
	and		m.instanceid					=		@InstanceId_el			--	@instanceid_event
	;
			--set	@AddOrEdit						=		1 --1 / 0; -- Optional override for development / testing / debugging


	-- Get parent Action InstanceId
	select	
		@RecordId_csa							=		i_a.anc_recordid									
	from	iso_trans.t_module			i
	inner join
			iso_trans.t_module_ancestor			i_a		--	Parent Instance
	on		i_a.recordid								=		i.id
	where	i.id								=		@recordid_event
	;

	-- Get record approve reject and new due date data
	
	select	
		@id_csa_el_ApproveorReject			=		csa_d1.value_uniqueidentifier
		,@date_csa_el_NewDueDate			=		csa_d1.value_datetime
		
	from	iso_trans.t_module			el	

    left join
			iso_trans.t_module_data				csa_d1
	on		csa_d1.recordid						=		el.id
	and		csa_d1.moduledefinitionid			=		@ModDefId_csa_el_ApproveRejctRequest
	
	left join
			iso_trans.t_module_data				csa_d2
	on		csa_d2.recordid						=		el.id
	and		csa_d2.moduledefinitionid			=		@ModDefDate_csa_el_NewDueDate
	
	where	el.id								=		@recordid_event
	and		el.instanceid						=		@InstanceID_el
	;

	-- Edit 1
	if @debug = 1
	begin
		select	@AddOrEdit							as		'@AddOrEdit'
				,@RecordId_csa						as		'@RecordId_csa'
				-- ,@id_csa_el_ApproveorReject			as		'@id_csa_el_ApproveorReject'
	end
	
		if @id_csa_el_ApproveorReject is not null 
		begin
		
			if	@id_csa_el_ApproveorReject			=		@SrcItemId_ApproveRejectRequest_Approved
			begin
		
				-- Update Constrol Self Assessment Status
				insert into #t_Data_Table
					(
						 ReferenceId
						,InstanceId
						,ModuleId
						,RecordId
						,RecordNumber
						,Dv
					--	,ProcessFlowId
					--	,ChecklistStatusId
					--	,RowNumber
					--	,Anc_ReferenceId
					--	,Anc_InstanceId
					--	,Anc_RecordId
					--	,Anc_RecordNumber
					--	,Anc_RowNumber
						,ModuleDefinitionId
						,[Value]
						,HierarchyLevel
					--	,HyperlinkTitle
					--	,LanguageId
						,SkipEvents
					)
					select	 @RecordID_csa							as		ReferenceId
							,@InstanceID_csa						as		InstanceId
							,@ModuleID_csa							as		ModuleId
							,@RecordID_csa							as		RecordId
							,csa.recordnumber						as		RecordNumber
							,csa.dv									as		Dv
							,@ModDefId_csa_Status					as		ModuleDefinitionId
							,@SrcItemId_Status_In_progress			as		[Value]
							,1										as		HierarchyLevel
							,0										as		SkipEvents
					from	iso_trans.t_module						csa
	
					where	csa.id									=		@RecordID_csa
					and		csa.instanceid							=		@InstanceID_csa
				;
				-- Update Constrol Self Assessment AssessmentDate
				insert into #t_Data_Table
					(
						 ReferenceId
						,InstanceId
						,ModuleId
						,RecordId
						,RecordNumber
						,Dv
					--	,ProcessFlowId
					--	,ChecklistStatusId
					--	,RowNumber
					--	,Anc_ReferenceId
					--	,Anc_InstanceId
					--	,Anc_RecordId
					--	,Anc_RecordNumber
					--	,Anc_RowNumber
						,ModuleDefinitionId
						,[Value]
						,HierarchyLevel
					--	,HyperlinkTitle
					--	,LanguageId
						,SkipEvents
					)
					select	 @RecordID_csa							as		ReferenceId
							,@InstanceID_csa						as		InstanceId
							,@ModuleID_csa							as		ModuleId
							,@RecordID_csa							as		RecordId
							,csa.recordnumber						as		RecordNumber
							,csa.dv									as		Dv
							,@ModDefDate_csa_AssessmentDate			as		ModuleDefinitionId
							,@date_csa_el_NewDueDate				as		[Value]
							,1										as		HierarchyLevel
							,0										as		SkipEvents
					from	iso_trans.t_module						csa
	
					where	csa.id									=		@RecordID_csa
					and		csa.instanceid							=		@InstanceID_csa
				;
			end
			else
			begin
					-- Update Action Due Date
					insert into #t_Data_Table
						(
							 ReferenceId
							,InstanceId
							,ModuleId
							,RecordId
							,RecordNumber
							,Dv
						--	,ProcessFlowId
						--	,ChecklistStatusId
						--	,RowNumber
						--	,Anc_ReferenceId
						--	,Anc_InstanceId
						--	,Anc_RecordId
						--	,Anc_RecordNumber
						--	,Anc_RowNumber
							,ModuleDefinitionId
							,[Value]
							,HierarchyLevel
						--	,HyperlinkTitle
						--	,LanguageId
							,SkipEvents
						)
						select	 @RecordID_csa						as		ReferenceId
								,@InstanceID_csa					as		InstanceId
								,@ModuleID_csa  					as		ModuleId
								,@RecordID_csa						as		RecordId
								,csa.recordnumber					as		RecordNumber
								,csa.dv								as		Dv
								,@ModDefId_csa_Status				as		ModuleDefinitionId
								,@SrcItemId_Status_Expired			as		[Value]
								,1									as		HierarchyLevel
								,0									as		SkipEvents

						from	iso_trans.t_module					csa
	
						where	csa.id								=		@RecordID_csa
						and		csa.instanceid						=		@InstanceID_csa
					;

			end
		end


	-- Edit 1

/*	=============================================================================================================================================================
	MODIFY:													Add your event code here - END
	=============================================================================================================================================================	*/


/*	=============================================================================================================================================================
	STANDARD:													PREPARE TVP TABLES - START
	=============================================================================================================================================================	*/
if	(select	count(1) from #t_Data_Table)	=	0
begin
	if	@LogEventActivity					=	1
	begin
		exec iso_bespoke.sp_SQL_Event_Logger
			 @EventName						=	'AfterAdd - Update Action Due Date and Action Status'
			,@Position						=	'End'
		;
	end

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
	set		dt.RowNumber				=	cr.CalculateRowNumber
	from	#t_Data_Table				dt
	inner join
			#t_Calculate_Row_Number		cr
	on		cr.InstanceId				=	dt.InstanceId
	and		cr.ReferenceId				=	dt.ReferenceId
	;
			
	update	dt
	set		dt.Anc_RowNumber			=	cr.CalculateRowNumber
	from	#t_Data_Table				dt
	inner join
			#t_Calculate_Row_Number		cr
	on		cr.InstanceId				=	dt.Anc_InstanceId
	and		cr.ReferenceId				=	dt.Anc_ReferenceId
	where	dt.Anc_RecordId				is null
	and		dt.Anc_ReferenceId			is not null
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

if	@TvpOrImport = 0
begin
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
			,case	-- Edit 1
				when	SkipEvents		is not null 
					then				SkipEvents							
				else	@SkipEvents
			end											as	skipevent
			,@instanceid_event							as	eventinstanceid
			,@recordid_event							as	eventrecordid
			,dt.ChecklistStatusId						as	checkliststatusid
	from	#t_Data_Table								dt
	;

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
	inner join
			iso_core.t_module_definition_translation	mdt
	on		mdt.moduledefinitionid						=	dt.ModuleDefinitionId
	and		mdt.languageid								=	@LanguageId
	;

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

	set @DebugTime_End = getdate();
	
	print concat('After Table Variable Inserts - ', datediff(millisecond, @DebugTime_Start, @DebugTime_End));

	if	(	select	count(1)
			from	@tvp_item
			where	eventinstanceid is null
			or		eventrecordid	is null
		)	> 0
	begin
		;throw 50001, 'Event InstanceId or Event RecordId has not been populated in tvp header table', 1;
		return;		
	end
end	
--	if	@TvpOrImport = 0

else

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
			,pf.id										as	processflowid		--	You have to specify process flow when using import proc
			,dt.RecordId								as	id
			,dt.ModuleId								as	moduleid
			,dt.InstanceId								as	instanceid
			,isnull(dt.RecordNumber, 0)					as	recordnumber
			,dt.Dv										as	dv
			,dt.RowNumber								as	[row]
			,null										as	skipevent
			,@instanceid_event							as	eventinstanceid
			,@recordid_event							as	eventrecordid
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
	
	if	(	select	count(1)
			from	iso_trans.t_import_item	i
			where	(
							i.eventinstanceid	is null 
						or	i.eventrecordid		is null
					)
			and		i.batchid					=	@BatchId
		)	> 0
	begin
		;throw 50002, 'Event InstanceId or Event RecordId has not been populated in the iso_trans.t_import_item table', 1;
		return;		
	end
end
--	if	@TvpOrImport = 1

/*	=============================================================================================================================================================
	STANDARD:													Prepare Tvp Tables - END
	=============================================================================================================================================================	*/


/*	=============================================================================================================================================================
	STANDARD:													EXECUTE PLATFORM PROC - START
	=============================================================================================================================================================	*/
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
			if	@LogEventActivity		=	1		
			begin
				exec iso_bespoke.sp_SQL_Event_Logger
					 @EventName			=	'AfterAdd - Update Action Due Date and Action Status'
					,@Position			=	'Before iso_trans.spe_module_data_tvp'
				;
			end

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
		
		else
				
		if @TvpOrImport = 1
		begin	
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

		if	@LogEventActivity		=	1		
		begin
			exec iso_bespoke.sp_SQL_Event_Logger
				 @EventName			=	'AfterAdd - Update Action Status'
				,@Position			=	'End'
			;
		end
	end
	--	@Debug = 0
end
--	if	(select count(1) from @tvp_Item) > 0
--	or	(select count(1) from iso_trans.t_import_item where batchid = @BatchId) > 0

/*	=============================================================================================================================================================
	STANDARD:													Execute Platform Proc - END
	=============================================================================================================================================================	*/