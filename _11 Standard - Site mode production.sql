USE [IsoMetrix_Client_Masthead_Prod]
GO
/****** Object:  StoredProcedure [iso_bespoke].[sp_dataload_notification]    Script Date: 1/27/2025 9:09:04 AM ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
/*
Created By				: Munkh-Erdene Tsolmonbayar

Date					: 2023/08/16
Funtion					: Import/Integration for Stakeholder and Users	-	Developed for Lancet laboratories
Supporting Documents	: 
 
Deployment Site			: https://isometrix.lancetlaboratories.co.za

EventName				: DailyJob_DataLoadIntoIsometrix_Employees
Execution				: Daily at 1AM
Replicator Module		: Stakeholder Individuals and Users

Modification History:
----------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date				Modified By				Change Code			Reason for modification
----------------------------------------------------------------------------------------------------------------------------------------------------------

----------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------
*/
-- previous step on the job (update employees) 
-- # indicates current job
-- 1. exec [iso_bespoke].[sp_insertupdate_integration_masthead_userlist] 
-- #. exec [iso_bespoke].[sp_dataload_notification]

--ALTER procedure [iso_bespoke].[sp_dataload_notification]
--as
--begin

  declare @debug bit = 1; -- 0: run script, 1: debug script

  if (select count(batchid) from [iso_bespoke].[t_integration_masthead] where BatchStatus in (2, 4, 7) and [Type] = 'data') > 0
  begin -- main start 
    begin try -- main try start

      declare @Integration_BatchID                                          uniqueidentifier = '39B88140-A980-41FA-AF56-5951CE9E89B2';

      -- 0 - Not processed    
      -- 1 - Processed
      -- 2 - Under processing
      -- 3 - Exception
      -- 4 - Received
      -- 5 - Receiving
      -- 6 - Reading
      -- 7 - Created
      -- 8 - Failed 

      --select top 1 @Integration_BatchID = BatchId from iso_bespoke.t_integration_masthead where BatchStatus in (2, 7, 4) and [Type] = 'data' order by SystemCreateDateTime desc
	  
      ---------------------------------------------------------------------------------------------------------------------------
      -- DROP ALL TEMP TABLES IF THEY EXIST
      ---------------------------------------------------------------------------------------------------------------------------
  
      if Object_Id(N'tempdb..#SplitResult')                         Is Not Null Drop Table #SplitResult;
      if Object_Id(N'tempdb..#SourceItemTextReplace')               Is Not Null Drop Table #SourceItemTextReplace;
      if Object_Id(N'tempdb..#temp_t')								Is Not Null Drop Table #temp_t;
	      
      -------------------------------------------------------------------------------------------------------------------------
      -- ROP ALL TEMP TABLES IF THEY EXIST
      -------------------------------------------------------------------------------------------------------------------------
      
      -------------------------------------------------------------------------------------------------------------------------
      --CREATE ALL TEMP TABLES
      -------------------------------------------------------------------------------------------------------------------------	
      
      create table #temp_t (
	      id bigint identity(1,1)
	      ,entityKeyName nvarchar(255) collate Latin1_General_CI_AS
	      ,entityKeyValue nvarchar(255) collate Latin1_General_CI_AS
	      ,action nvarchar(255) collate Latin1_General_CI_AS
	      ,failureReason nvarchar(255) collate Latin1_General_CI_AS
	      ,isFailed nvarchar(255) collate Latin1_General_CI_AS
	      ,isProcessed nvarchar(255) collate Latin1_General_CI_AS
	      ,new_engagementrequiredfor nvarchar(255) collate Latin1_General_CI_AS
	      ,activitylistsla nvarchar(255) collate Latin1_General_CI_AS
      );
	  
      -------------------------------------------------------------------------------------------------------------------------
      --CREATE ALL TEMP TABLES
      -------------------------------------------------------------------------------------------------------------------------
      
      /***********************************************************************************************************************/
      ------------------------------------DECLARATION OF VARIABLES--------------------------------------------------							
      /***********************************************************************************************************************/
      Declare  
        @sessionuserid Uniqueidentifier
        ,@sessionid Uniqueidentifier
        ,@languageid UniqueIdentifier
        ,@xml Xml
        ,@bit_bi_debug Bit = @debug
        ,@txt_eventName nvarchar(max)
        ,@addInfoText nvarchar(max)
        ,@TvpOrImport bit = 1
        ,@SkipMaterialization bit = 0 
        ,@SkipEvents bit = 0
      
	    ,@email_subject nvarchar(max)
	    ,@email_header nvarchar(max)
	    ,@email_body nvarchar(max)
	    ,@email_footer nvarchar(max)
	    ,@recipients nvarchar(255)

        ,@tvp_item iso_trans.tt_spe_module_data_item
        ,@tvp_item_data iso_trans.tt_spe_module_data_item_data
        ,@tvp_item_ancestor iso_trans.tt_spe_module_data_item_ancestor
        ,@tvp_item_checklist iso_trans.tt_spe_module_data_item_checklist
        
        ,@SourceItemList iso_custom.tt_SourceItemList
        ,@TvpSourceItem iso_core.tt_source_item_data
        /*--------------------------------------------- acronyms ---------------------------------------------*/
        --si	--Stakeholder Individual
        --xxx	XXXXXXX
      
        /*------------------------------------------- module info --------------------------------------------*/
      
        /*------------------------------------------- module info --------------------------------------------*/		
          
        /*-------------------------------------- module definition info --------------------------------------*/
          
        /*------------------------------------------- Start Stakeholder Individual --------------------------------------------*/		
        /*------------------------------------------- End Stakeholder Individual --------------------------------------------*/
      
        /*-------------------------------------- module definition info --------------------------------------*/
        ,@String NVarChar(max)   
        ,@Delimiter CHAR(1) = ','
        ,@StartPosition INT = 1
        ,@EndPosition INT
        ,@Part nVARCHAR(max)
      
        /*-------------------------------------- declaration of any user defined source items --------------------------------------*/
      
        /*--(SourceId - 1E104589-8C0E-438D-A262-E0232782EB23 (Gender)----------------------------------------------------------------*/
        ,@src_si_Gender_Female UniqueIdentifier =	N'C73E32A3-A24F-4AA8-83B4-FD6A8AF84E54'
        ,@src_si_Gender_Male UniqueIdentifier	= N'D2AF7F03-7D4E-410D-BB45-F84F37234F81'
        /*---------------------------------------------------------------------------------------------------------------------------*/
            
        /*--SourceId - A4DA691B-B7B2-406A-A535-7D4F9B92A5B9 (Yes / No (1/0))----------------------*/
        ,@src_yesno10_no UniqueIdentifier	= 'E4DB7081-5761-4AE9-B28E-2F709771E997'	--No
        ,@src_yesno10_yes UniqueIdentifier = '14F2FBA0-4B57-42AA-9CBA-F1D9C372D3E6'	--Yes
        /*-----------------------------------------------------------------------------------------------------------------*/
            
        ,@sourceid_activeinactive UniqueIdentifier = 'F51062FC-05B8-42E8-9B29-7CFD52D1E775'	--Active / Inactive	
        /*--SourceId - F51062FC-05B8-42E8-9B29-7CFD52D1E775 (Active / Inactive)----------------------*/
        ,@src_activeinactive_active UniqueIdentifier = '5868055A-5368-4F65-B9DF-C6220408FB8C'	--Active
        ,@src_activeinactive_inactive UniqueIdentifier = '396A9071-2420-4F72-A986-171091D0C3BA'	--Inactive
        /*-----------------------------------------------------------------------------------------------------------------*/
      
        ,@sourceid_industry UniqueIdentifier = '5FFAA160-F7C8-48CF-92A7-693A4315C723'	--Industry	
        /*--SourceId - 5FFAA160-F7C8-48CF-92A7-693A4315C723 (Industry)----------------------*/
        ,@src_industry_oilandgas UniqueIdentifier	= 'B3390A94-9CE8-47FA-B325-FD9E77948F68'	--Oil and Gas
        ,@src_industry_manufacturing UniqueIdentifier	= '5AB21303-2C23-4630-9D76-F6D5E3A7FBE8'	--Manufacturing
        ,@src_industry_mining UniqueIdentifier = '7A795AF6-AA4C-4822-8A12-9F50F947D206'	--Mining
        /*-----------------------------------------------------------------------------------------------------------------*/
      
        /*---------------------------------------------------------------------------------------------------------------------------*/
      
        ,@sourceid_levellist UniqueIdentifier = N'CCBF511A-4701-4AE2-8C41-17AC3CC1900E'	--LevelList
        ,@sourceid_viewlist UniqueIdentifier = N'F2944F64-A231-4273-9388-CB22351B6396'	--ViewList
        ,@sourceid_userlist uniqueidentifier = N'7bff7361-a659-4c00-999f-63b5add09f01' --Userlist
        ,@sourceid_title uniqueidentifier = N'E55D22FE-83D8-4D3F-AE31-439926D38694' --Titlelist
	    ,@sourceid_region uniqueidentifier = N'9A82458F-14EB-4D91-9961-C08DA8748226'
	    ,@sourceid_jobprofile uniqueidentifier = 'F6361060-8F55-405A-846D-AA4DC4634F05' -- Job profile
        ,@sourceid_nationality uniqueidentifier = N'A5C5C027-DEC9-4B56-90E4-F345B673A02A' --Nationality
        ,@state_visible_id_active Uniqueidentifier = N'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
        ,@state_visible_id_inactive Uniqueidentifier = N'69F5C323-0A31-4EAE-AEB2-2E6B4F935CDD'
        ,@ELAB Uniqueidentifier	= N'DD94C8D1-CB5A-4148-A1B7-CE88EE5579F7'
        
        /*---------------------------------------------------------------------------------------------------------------------------*/
        ,@accountLock_adminLocked Uniqueidentifier = '3028C472-EF64-46DC-AECF-D34B0F99A31B' --admin lock
        ,@user_template_LineManager Uniqueidentifier = '38288667-36E3-40E4-AED0-B9B6F54A7C72' --Line manager
        ,@user_template_JobProfile Uniqueidentifier = '80805C06-49DE-4509-9A15-1FE0B1B86F79' --Job profile
        ,@user_template_Title Uniqueidentifier = 'A517E7C1-EB8E-42A4-BFA3-CFA8C623FA4A' --Title
        ,@user_template_alternativemail Uniqueidentifier = '1FEBF06B-04B3-4FA8-99DD-C0D2E2B791F0' --laetrnative email
        ,@user_template_homenumber Uniqueidentifier	= '1A1DF463-589A-4304-8B49-D529B7C6647B' --home number
        ,@user_template_workaddress Uniqueidentifier = '084545B5-7E07-4594-9596-B3E369048A5D' --workaddress
        ,@user_template_homeaddress Uniqueidentifier = '866FE52C-FFDD-4BFA-8E78-0673EBEB3FF6' --homeaddress
        ,@user_template_designation Uniqueidentifier = '32EC01E1-2FE2-4494-BC7B-1B5797AC3CF6' --designation
        ,@user_template_department Uniqueidentifier	= 'b63012ab-c12f-48f4-a7b7-b0a0083bd62d' --udf_department
        
        ,@user_template_mobilenumber Uniqueidentifier =	'295fd3be-3838-4d9e-88d2-ef2ad9fea576' --mobile number
        ,@user_template_surName Uniqueidentifier = 'a834e5ed-a31d-4d48-888c-dbb75830cde6' --Surname
        ,@user_template_firstName Uniqueidentifier = '38ab8b84-24ff-47f4-bb63-f7c20f413ad6' --First name
        ,@user_template_email uniqueidentifier = '8b10ce85-1056-48e7-952d-6f51d1a446e2' -- email
        ,@user_template_userid uniqueidentifier = 'cd541782-991f-4646-affa-7536b4eb8bda' -- udf user id 
        ,@user_default_interface Uniqueidentifier = '8bebf651-875b-4fe2-b666-137ccf5ffd3f' -- EHS Solution Interface 
      
	    ,@user_group_logger uniqueidentifier = '67ba5395-0764-43bd-988a-7729a25ae300' -- Logger
	    ,@user_group_external uniqueidentifier = '8c46cab3-681f-4bb7-b1c8-2dde8d23de36' -- Logger
        ,@user_group_clientslaacorprate Uniqueidentifier = '09b3a62d-2aab-4dc6-8cbb-fb6a46a3d41e' --IsoMetrixFullUserIA
	    ,@viewid_general uniqueidentifier = '2D05206F-B706-475B-B686-840A9B892278'
        
        ,@level_headoffice uniqueidentifier = 'c809d2ab-b70a-4661-a60c-c0c8ff4882f0'
        ,@levelview_main uniqueidentifier = '12832995-FD5D-47D1-969B-874EB9C1D508'
      
        /*-------------------------------------- declaration of any user defined source items ---------------------------------------*/
      
        /*----------------------------------------- adhoc variables  -----------------------------------------*/
              
        /*------------------------------------------ acronyms --------------------------------------------*/
        --	@id_			UniqueIdentifier	--dropdown/checkbox list
        --	@txt_			NVarChar(Max)		--nvarchar(text) / conversion of source items into text
        --	@dec_			Decimal(19,5)		--nvarchar(decimal) 
        --	@bit_			Bit					--checkbox / any boolean values
        --	@int_			Int					--for any integer variables that would be required
        --	@dt_			Date				--Dates
        /*------------------------------------------ acronyms --------------------------------------------*/
            
        ,@int_batchid int
        ,@tvp_sourceid iso_core.tt_sourceid_import  
        ,@id int	 --only for while counter
        ,@counter int 
        ,@count1 int 
        ,@count2 int 
        ,@newUserId nvarchar(max) = ''
        ,@counter1 INT
        ,@viewnumber INT
        ,@currentLevelview uniqueidentifier
        ,@currentUserGroupID uniqueidentifier = '09b3a62d-2aab-4dc6-8cbb-fb6a46a3d41e'
        ,@useremail nvarchar(max)
        /*----------------------------------------- adhoc variables  -----------------------------------------*/
      
        /***********************************************************************************************************************/
        ------------------------------------DECLARATION OF VARIABLES---------------------------------------------------							
        /***********************************************************************************************************************/
        ,@curNewUserRow int
        ,@maxNewUserRow int
        ,@curNewUserPermissionRow int
        ,@maxNewUserPermissionRow int
        ,@currentNewUserId uniqueidentifier
        ,@currentNewLevelviewId uniqueidentifier
	    ,@currentLevelId uniqueidentifier 
	    ,@currentLevelViewId uniqueidentifier
	    ,@currentViewId uniqueidentifier 
        ,@currentNewUserGroupID uniqueidentifier
        ,@currentOrgStructureId uniqueidentifier
      /***********************************************************************************************************************/
      ----------------------------------- Own Select Statements / Logic--------------------------------------------------------
      /***********************************************************************************************************************/
      -------Get Session and user id
    
      select Top 1 
        @sessionid =	s.id
        ,@sessionuserid =	l.userid
      from iso_core.t_user u
      Join iso_core.t_login l on l.userid = u.id
      Join iso_core.t_session s On s.loginid	=	l.id
      Where u.id = 'A0F23DB3-E96A-4E31-9C0A-B411663FCCA0'
      order by l.sq desc 
      
      -- This will set the languageid to the default language for the user, otherwise English
      Select   
        @languageid		=	IsNull
      ((Select  l.languageid From iso_core.fn_inline_language(@sessionuserid) l)
      ,(Select top 1 id from iso_core.t_language where [name] = 'English'));
    
      /***********************************************************************************************************************/
      ----------------------------------- Source item --------------------------------------------------------
      /***********************************************************************************************************************/
    
      insert into @TvpSourceItem
      (
        sourceid
        ,sourceitemid
      ) 
      select 
        sourceid 
        ,sourceitemid
      from iso_trans.t_source_item_text
      where sourceid in (
	      @sourceid_levellist    
	      ,@sourceid_region
	      ,@sourceid_jobprofile
	    )
      and isactive = 1 
    
      exec iso_core.LoadSourceItemText
	      @SessionUserId = @SessionId
	      ,@SessionId = @SessionUserId    
	      ,@ProxyUserId = null 
	      ,@LanguageId = @LanguageId   
	      ,@TvpSourceItem = @TvpSourceItem;
    
      /***********************************************************************************************************************/
      -------------------------------------------Import for Users--------------------------------------------------------------
      /***********************************************************************************************************************/
	  select @Integration_BatchID 

	  insert into #temp_t (entityKeyName, entityKeyValue, action, isProcessed, isFailed, failureReason, new_engagementrequiredfor, activitylistsla)
	  select distinct
	  	'Account'
		,accountid
		,action
		,0
		,isFailed
	    ,FailureReason
		,new_engagementrequiredfor
		,activitylistsla
	  from iso_bespoke.t_integration_masthead_account ia
	  left join iso_trans.t_module_data md 
	  on md.moduledefinitionid = '1C16DE4A-B53D-482F-9F63-34A9DBCCFE32'
	  and md.value_nvarchar = ia.accountid
	  left join iso_trans.t_module m
	  on md.recordid = m.id
	  and m.instanceid = '2D4B7042-3E2E-495C-A77F-1642D10D5F1E'
	  where isFailed = 1
	  and batchid = @integration_batchid
	  --and (FailureReason <> 'The required fields were not found for creation. Field: Registered Name' and Action <> 'Update')
	  -- and m.id is null
	  -- and AccountID not in (
		--'11F63B56-58B8-EF11-B48E-0022489B6999'
		--,'27458F7F-5DB8-EF11-B48E-0022489B6999'
		--,'5E34CDB4-58B8-EF11-B48E-0022489B6999'
		--,'631D4482-48D2-EF11-B48F-0022489B6999'
		--,'ADFE78E2-28B2-EF11-B48E-0022489B6999'
		--,'68FB1850-F4B1-EF11-B48E-0022489B6999'
		--,'30350164-5FA2-EF11-B48C-0022489B6999'
		--,'C287BA44-69A2-EF11-B48C-0022489B6999'
		--,'B9FF5DF6-BBB7-EF11-B48E-0022489B6999'
	  -- )
	  --and createdDateTime between '2024-11-01 00:00:00.000' and '2025-01-31 00:00:00.000'
	  group by AccountId, action, isFailed, FailureReason, activitylistsla, new_engagementrequiredfor
	  union all
	  select distinct
	  	'Contact'
	  	,ic.contactid
		,ic.[action]
		,0
		,ic.isFailed
		,ic.failurereason
		,ic.new_engagementrequiredfor
		,ic.activitylistsla
	  from iso_bespoke.t_integration_masthead_contact ic
	  --left join iso_trans.t_module_data md 
	  --on md.moduledefinitionid = 'E817D80F-F456-4CBA-BE23-1759745DD0A5'
	  --and md.value_nvarchar = ic.contactid
	  --left join iso_trans.t_module m
	  --on md.recordid = m.id
	  --and m.instanceid = 'E686D312-3E2F-4E66-9EAD-AC71C09267DD'
	  where ic.isFailed = 1
	  --and ic.createdDateTime between '2024-11-01 00:00:00.000' and '2025-01-31 00:00:00.000'
	  --and ic.failureReason = 'The required fields were not found for creation. Field: ActivityListSLA'
	  --and ic.new_engagementrequiredfor = 'NONE'
	  --and m.id is null
	  and ic.batchid = @integration_batchid
	  group by ContactId, action, activitylistsla, isFailed, FailureReason, entityKeyValue, new_engagementrequiredfor
	  union all
	  select distinct
	  	'UserAccess'
	  	,case when UserId is null then entityKeyValue else UserId end 
		,null
	  	,0
	  	,isFailed
	  	,FailureReason
		,null
		,null
	  from iso_bespoke.t_integration_masthead_userlist
	  where batchid = @integration_batchid
	  and isFailed = 1
	  group by UserId, isFailed, FailureReason, entityKeyValue

      /***********************************************************************************************************************/
      ---------------------------------------------- Create query - Users -----------------------------------------------------
      /***********************************************************************************************************************/
    
      if (select count(*) from #temp_t) > 0 
      begin -- user creation start
        
	      set @email_subject = 'Masthead integration failure notification';
      
		  set @email_header = N'
			<p><i>This is an automated email from RiskMaster. Please do not reply to this email.</i></p>
			<p><b>MASTHEAD INTEGRATION FAILURE NOTIFICATION</b></p>
			<table style="width: 900px; border-collapse: collapse; border: 1px solid #111;">
				<thead> 
					<th style="border: 1px #111 solid;">ID</th>
					<th style="border: 1px #111 solid;">Entity Key Name</th>
					<th style="border: 1px #111 solid;">Entity Key Value</th>
					<th style="border: 1px #111 solid;">new_engagementrequiredfor</th>
					<th style="border: 1px #111 solid;">ActivityListSLA</th>
					<th style="border: 1px #111 solid;">Action</th>
					<th style="border: 1px #111 solid;">Failure Reason</th>
				</thead>
				<tbody>
		  ';

		  set @email_footer = N'</tbody></table>';

		while exists (select top 1 id from #temp_t where IsProcessed = 0)
	    begin -- start - while
	    	
			set @id = (select top 1 id from #temp_t where isProcessed = 0);

			select @email_body = @email_body + concat(N'
	      		<tr>
					<td style="border: 1px #111 solid;">', id, '</td>
					<td style="border: 1px #111 solid;">', entityKeyName, '</td>
					<td style="border: 1px #111 solid;">', entityKeyValue, '</td>
					<td style="border: 1px #111 solid;">', new_engagementrequiredfor, '</td>
					<td style="border: 1px #111 solid;">', ActivityListSLA, '</td>
					<td style="border: 1px #111 solid;">', Action, '</td>
					<td style="border: 1px #111 solid;">', FailureReason, '</td>
				</tr>
			')
			from #temp_t
			where id = @id;

			update #temp_t
			set IsProcessed = 1
			where id in (
	        select top 1 id
	        from #temp_t
	        where IsProcessed = 0
	      );
        end -- end while 

        if @debug = 0
	      begin
	        exec iso_core.spe_sendmail
	          @sessionid = @sessionid
	          ,@sessionuserid = @sessionuserid
	          ,@proxyuserid = null
	          ,@profile_name = 'IsoMetrixMail'
	          ,@recipients = 'munkh-erdene@revdevasia.com; bbruiners@masthead.co.za; support@masthead.freshdesk.com; janlo.ungerer@ioco.tech'
	          ,@subject = @email_subject
	          ,@body = @email_body
	          ,@body_format = 'HTML';
	      end
	      else if @debug = 1
	      begin
	        select * from #temp_t;
			select @email_header + @email_body + @email_footer;
	      end
      end   -- user creation end 
    
      --exec [iso_bespoke].[sp_insertupdate_integration_masthead] 
      --  @BatchId = @Integration_BatchID
      --  ,@BatchStatus = 1
      /***********************************************************************************************************************/
      --------------------------------------------------------- End -----------------------------------------------------------
      /***********************************************************************************************************************/
    end try -- main try end 
    begin catch -- main catch start    
      select 
        'main error'
        ,@integration_BatchID
        ,@txt_eventName
        ,ERROR_MESSAGE() AS ErrorMessage
        ,ERROR_NUMBER() AS ErrorNumber
        ,ERROR_SEVERITY() AS ErrorSeverity
        ,ERROR_STATE() AS ErrorState
        ,ERROR_LINE() AS ErrorLine
        ,ERROR_PROCEDURE() AS ErrorProcedure
        ,N'MAIN ERROR'
	  
      --exec [iso_bespoke].[sp_insertupdate_integration_masthead] 
      --  @BatchId = @Integration_BatchID
      --  ,@BatchStatus = 8

    end catch -- main catch end 
  end -- main -end 
--end  -- proc end 