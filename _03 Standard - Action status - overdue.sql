/*	-- EVENT INFO
=================================================================================================================================================================
Created by						:	Unknown
Event name						:	OnSchedule - Overdue Actions

Trigger type					:	On Schedule
Run script						:	5am 

Module instance					:	Adhoc-Actions
Function						:	To set overdue actions overdue
Operating parameters			:	
Date created					:	Unknown
Current application version		:	V4.14.0



Modification History:
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date	| App Version	| Modified By		| Edit No	|	Reason for update	|	Summary
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
1 Dev 2020		V4.14		Wilhelm Oosthuizen		1	  	Action view is no longer working and a good time to update to read from the tables directly.
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
9 April 2021	V4.14		Wilhelm Oosthuizen		2		Corrected when there is a null processflow.	  						
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
													3	  						
=================================================================================================================================================================
*/

--Exec iso_bespoke.sp_BI_Event_Logger  @eventName = N'OnSchedule - Overdue Actions',@position = N'start'

Insert Into iso_bespoke.t_BI_Event_Logger(
						 Servername		
						,DatabaseName	
						,EventName		
						,Position		
						,LogDateTime	
						,ErrorMessage

						)	
		select @@SERVERNAME
			  ,DB_NAME()
			  ,N'OnSchedule - Overdue Actions'
			  ,N'start'
			  ,GETDATE()
			  ,ERROR_MESSAGE() 

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
--DROP ALL TEMP TABLES IF THEY EXIST
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
If Object_Id(N'tempdb..#t_header_records')									Is Not Null					Drop Table #t_header_records;
If Object_Id(N'tempdb..#t_data_records')									Is Not Null					Drop Table #t_data_records;
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
--DROP ALL TEMP TABLES IF THEY EXIST
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
--CREATE ALL TEMP TABLES
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
Create Table #t_header_records
(
	id																		Int							Identity(1, 1) Primary Key
	,recordid																UniqueIdentifier
	,moduleid																UniqueIdentifier
	,instanceid																UniqueIdentifier
	,recordnumber															Int
	,ProcessFlowID															UniqueIdentifier
	,dv																		DateTime2(3)	
	,anc_instanceid															UniqueIdentifier
	,anc_recordid															UniqueIdentifier
	,anc_recordnumber														Int
)

Create Table #t_data_records
(
	id																		Int							Identity(1, 1) Primary Key
	,recordid																UniqueIdentifier
	,instanceid																UniqueIdentifier
	,moduledefinitionid														UniqueIdentifier
	,value																	NVarChar(Max)
	,hierarchy_level														NVarChar(Max)
	,isurl																	NVarChar(10)
	,fileid																	NVarChar(100)
	,fileid_secondary														NVarChar(100)
	,hyperlink_title														NVarChar(Max)
)
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
--CREATE ALL TEMP TABLES
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

/***********************************************************************************************************************/
------------------------------------DECLARATION OF ANY USER DEFINED SOURCE ITEM------------------------------------------							
/***********************************************************************************************************************/

Declare
	/*-- Action Status Id's (SourceId - B92138E4-FEA6-463E-9DEC-66245922E6D4 (Action Status))------------------------------------------*/
	  @src_status_awaitingsignoff											UniqueIdentifier	=	N'CE204A31-40C0-46E0-9078-EFD2D6D372D1'
	 ,@src_status_cancelled													UniqueIdentifier	=	N'AA06A0D9-9FCE-4A66-B393-4F0BC7AF4A74'
	 ,@src_status_completed													UniqueIdentifier	=	N'C644FC8B-AC46-47A1-B6EF-798B6A535F06'
	 ,@src_status_inprogress												UniqueIdentifier	=	N'EEA9995B-703D-42D7-AEFB-BAB92E77F591'
	 ,@src_status_overdue													UniqueIdentifier	=	N'DCFD5582-393E-4EF0-9A75-044F4C471C60'
	 ,@src_status_tobeinitiated												UniqueIdentifier	=	N'411FDC48-65ED-4C2F-9736-8328A2E08A10'
	 ,@UserToUse															nvarchar(max)		= 'V3Import'
	/*---------------------------------------------------------------------------------------------------------------------------------*/
/***********************************************************************************************************************/
------------------------------------DECLARATION OF ANY MODULE DEFINITION IDS---------------------------------------------							
/***********************************************************************************************************************/

Declare  
	 @xml																	Xml
	,@sessionuserid															Uniqueidentifier
	,@sessionid																Uniqueidentifier
    ,@proxyuserid															UniqueIdentifier
	,@languageid															Uniqueidentifier
	
	,@xml_insert															Xml
	
	,@moduleid																Uniqueidentifier	=	N'EAA35FA1-8389-4D78-B97B-797D8BB9DAD0'	--Actions
		
	/*---- module definition info ----*/
	,@moddef_duedate														UniqueIdentifier	=	N'A1A7A250-4916-472D-A6A5-CDA980F5DA52'	--Action due date
	,@moddef_status															UniqueIdentifier	=	N'FEEDA1FF-BDED-41F2-A970-81E75BE28850'	--Status
	/*---- module definition info ----*/


-----------------------------------------------------------------------------------------------
--ASSIGN SESSION INFO
-----------------------------------------------------------------------------------------------
Select Top 1
	@xml																=	Concat(N'<iso sessionuserid="',a.id,N'" sessionid="',c.id,N'" proxyuserid="" languageid="A50A7F35-56F8-451E-82D9-946BD9ADEDB4"></iso>')
From
	iso_core.t_User														a 
	Join iso_core.t_login												b	On	b.userid = a.id
	Join iso_core.t_session												c	On	c.loginid = b.id
Where 
	a.id																=	'12A94A82-076F-4816-B05F-F8E45A00775D'
Order By
	b.dt																	Desc

--shred xml
Select   
	 @sessionuserid															=	(Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionuserid', N'nvarchar(max)')) f) -- N'B1F23DB3-E96A-4E31-9C0A-B411663FCCA0'--
    ,@sessionid																=	(Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionid', N'nvarchar(max)')) f)
    ,@proxyuserid															=	(Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@proxyuserid', N'nvarchar(max)')) f)
From     
	@xml.nodes(N'//iso') x(d);

--this will set the languageid to the language sent in, if not found it uses the default language for the user
Select   
	@languageid																=	IsNull
																				(
																					(    
																						Select Top 1 (Select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@languageid', N'nvarchar(max)')) f) From @xml.nodes(N'//iso') x(d)
																					)
																					,
																			        (     
																						Select  l.languageid From iso_core.fn_inline_language(@sessionuserid) l 
																					)
																				);

	Select  
		Top 1 
		@sessionuserid = a.id		
	   ,@sessionid = c.id	
	From
		iso_core.t_User a 
		Join iso_core.t_login b		On b.userid = a.id
		Join iso_core.t_session c	On c.loginid = b.id
	Where 
		a.username = @UserToUse


-----------------------------------------------------------------------------------------------
--ASSIGN SESSION INFO
-----------------------------------------------------------------------------------------------


/*CH01 - Updated the select to look at the tables and not the views.*/
Insert Into #t_header_records
(
	 recordid		
	,moduleid		
	,instanceid		
	,recordnumber
	,ProcessFlowID
	,dv				
	,anc_instanceid	
	,anc_recordid	
	,anc_recordnumber
)
Select Distinct
	rt.id
	,rt.moduleid
	,rt.instanceid
	,rt.recordnumber
	,rt.ProcessFlowID
	,rt.dv
	,rat.anc_instanceid
	,rat.anc_recordid
	,rat.anc_recordnumber		
From
	iso_trans.t_module							rt	
	Left Join iso_core.t_module_instance		mi		On	mi.id					=	rt.instanceid
	Left Join iso_trans.t_module_ancestor		rat		On	rat.recordid			=	rt.id
														And	rat.anc_instanceid		=	mi.ancid
	Left Join iso_trans.t_module_data			rdt0	On	rdt0.recordid			=	rt.id	
														And	rdt0.moduledefinitionid	=	@moddef_duedate
	Left Join iso_trans.t_module_data			rdt1	On	rdt1.recordid			=	rt.id	
														And	rdt1.moduledefinitionid	=	@moddef_status
Where
	Cast(rdt0.value_datetime As Date)												<	Cast(GetDate() As Date)
And	rdt1.value_uniqueidentifier														In	(@src_status_inprogress, @src_status_tobeinitiated)
and rt.moduleid						=	@moduleid
--and rt.recordnumber					=	4023844
/*CH01 - Updated the select to look at the tables and not the views.*/


Update Statistics #t_header_records

DECLARE @MaxBatchID BIGINT = isnull((select max(batchid) from iso_trans.t_import_item),0) + 1

Insert Into #t_data_records
Select
	recordid
	,instanceid
	,@moddef_status					
	,@src_status_overdue
	,N'1'
	,Null
	,Null
	,Null
	,Null
From
	#t_header_records
Option (Recompile)

/*CH02 - Correct Null ProcessFlow Values*/
update #t_header_records
SET ProcessFlowID	=	'130DB246-6AF4-4B1B-9D92-7C32366671BE'
where ProcessFlowID is null

--select @MaxBatchID
--select * from #t_header_records	 --where ProcessFlowID is null
--select * from #t_data_records
--return;


INSERT INTO [iso_trans].[t_import_item]
           ([batchid]
           ,[id]
           ,[moduleid]
           ,[instanceid]
           ,[processflowid]
           ,[recordnumber]
           ,[skipevent]
           ,[dv]
           ,[row]
           )
select distinct 
			@MaxBatchID
           ,recordid
           ,ModuleID
           ,InstanceID
           ,ProcessFlowID
           ,recordNumber
           ,1
           ,dv
           ,id
from #t_header_records
where id is not null			/*CH01 - Making sure logical data is inserted*/


INSERT INTO [iso_trans].[t_import_item_data]
           ([batchid]
           ,[id]
           ,[moduledefinitionid]
           ,[value]
           ,[languageid]
           ,[row]
           )
     select @MaxBatchID
           ,null
           ,ModuleDefinitionID
           ,Cast([value] as nvarchar(max))
           ,@languageID
           ,h.id
	from #t_data_records d
	join #t_header_records h on  d.instanceid			=	h.instanceid
								  And d.recordid		=	h.recordid
	where h.id is not null/*CH01 - Making sure logical data is inserted*/

	/*CH01 - Added a check that data exists before running the procedures*/
	if exists (select *	from [iso_trans].[t_import_item]		where batchid = @MaxBatchID)
	begin

		EXECUTE [iso_trans].[spe_module_data_import] 
		   @input_sessionuserid			=	@sessionuserid
		  ,@input_sessionid				=	@sessionid
		  ,@input_proxyuserid			=	NULL
		  ,@input_languageid			=	@languageid
		  ,@skip_materialization		=	1
		  ,@skip_events					=	1
		  ,@skip_notifications			=	1
		  ,@batchid						=	@MaxBatchID
	end
	/*CH01 - Added a check that data exists before running the procedures*/
	--select *	from [iso_trans].[t_import_item]		where batchid = @MaxBatchID
	--select *	from [iso_trans].[t_import_item_data] 	where batchid = @MaxBatchID 

	delete	from [iso_trans].[t_import_item]		where batchid = @MaxBatchID
	delete	from [iso_trans].[t_import_item_data] 	where batchid = @MaxBatchID 

--Exec iso_bespoke.sp_BI_Event_Logger  @eventName = N'OnSchedule - Overdue Actions',@position = N'end'

Insert Into iso_bespoke.t_BI_Event_Logger(
						 Servername		
						,DatabaseName	
						,EventName		
						,Position		
						,LogDateTime	
						,ErrorMessage

						)	
		select @@SERVERNAME
			  ,DB_NAME()
			  ,N'OnSchedule - Overdue Actions'
			  ,N'end'
			  ,GETDATE()
			  ,ERROR_MESSAGE() 