/*  -- EVENT INFO
=================================================================================================================================================================
Created by                      :	Soretha Hill
Event name                      :	OnSchedule - Update Permit Status to Expired
 
Trigger type                    :   <On Schedule>
Run script                      :   <Daily>
 
Module instance                 :	Permit 
Function                        :   Permit status will be set to expired once the expiry date is reached
Operating parameters            :  
Date created                    :
Current application version     :   4.16.8
 
Supporting documents            :   https://jira.isometrix.net/confluence/display/PROD/V4+Sustain%3A+Permit+Management+Requirement+Specification
Azure DevOps location           :   <URL>
 
 
Modification History:
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date | App Version   | Modified By       | Edit No   |   Reason for update   |   Summary
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
                                                    1                                                  
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
                                                    2                          
-----------------------------------------------------------------------------------------------------------------------------------------------------------------
                                                    3                          
=================================================================================================================================================================
*/
 
/*                                                      ==========================
                                                            SQL EVENT TEMPLATE
                                                        ==========================
 
                            ----------------------------------------------------------------------------------------
                            Look for the "MODIFY:" keyword which shows the sections in which to add your custom code
                            ----------------------------------------------------------------------------------------
 
    The following variables will be passed through by the platform, therefore they are not declared inside this script.
 
    These variables need to be declared temporarily during development / testing / debugging to simulate the platform's behaviour.
 
             @recordid_event                    uniqueidentifier    =   Id of the record which triggered the event
            ,@instanceid_event                  uniqueidentifier    =   Id of the instance in which the record which triggered the event resides
            ,@xml                               xml                 =   xml containing user / language info of the user that triggered the event
 
 
    =============================================================================================================================================================   */
-- /*                      Comment in THIS line during development / testing / debugging   |   Comment out when deploying the script
--  =============================================================================================================================================================

/*  =============================================================================================================================================================
    STANDARD:                                       DEVELOPMENT / TESTING VARIABLE DECLARATIONS & ASSIGNMENTS - START
    =============================================================================================================================================================   */
    declare  @xml                           xml
            ,@recordid_event                uniqueidentifier
            ,@instanceid_event              uniqueIdentifier    =   N'A90326BF-DBB9-4F7A-8D3C-FD35CE1AE669'	    --  <Instance Name>       --  MODIFY: Specify event instance id for dev / testing and the instance name in comments
         
            ,@RecordNumber_Test             int                 =	4  									    --  MODIFY: Specify record number for dev / testing
            ,@SessionUserId_Test            uniqueIdentifier   
            ,@SessionId_Test                uniqueIdentifier
            ,@LanguageId_Test               uniqueIdentifier    =   N'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'		--  English     MODIFY: if you need to test multi-language
            ,@StateVisibleId_Active         uniqueidentifier    =   N'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
    ;
 
    -- Get @SessionUserId and @SessionId for an active super user
    select   top 1
             @SessionUserId_Test        =   u.id
            ,@SessionId_Test            =   s.id
    from    iso_core.t_user             u
    inner join
            iso_core.t_user_account     ua
    on      ua.userid                   =   u.id
    and     ua.super                    =   1
    inner join
            iso_core.t_login            l
    on      l.userid                    =   u.id
    inner join
            iso_core.t_session          s
    on      s.loginid                   =   l.id
    where   u.state_visible_id          =   @StateVisibleId_Active
    order by
            s.rv desc
    ;
 
    select   @recordid_event            =   (   select  m.id
                                                from    iso_trans.t_module  m
                                                where   m.instanceid        =   @instanceid_event
                                                and     m.recordnumber      =   @RecordNumber_Test
                                            )
            ,@xml                       =   concat(N'<iso sessionuserid="', @SessionUserId_Test, '" sessionid="', @SessionId_Test, '" proxyuserid="" languageid="', @LanguageId_Test,'"></iso>')
    ;
--  =============================================================================================================================================================
--  STANDARD:                                       Development / Testing Variable Declarations & Assignments - END
--  =============================================================================================================================================================   */
 
 
/*  =============================================================================================================================================================
    STANDARD:                                               STANDARD VARIABLE & TABLE DECLARATIONS - START
    =============================================================================================================================================================   */
declare  @SessionUserId                     uniqueidentifier
        ,@SessionId                         uniqueidentifier
        ,@ProxyUserId                       uniqueidentifier
        ,@LanguageId                        uniqueidentifier
        ,@Xml_Input                         xml
         
		,@tvp_Item							iso_trans.tt_spe_module_data_item
		,@tvp_Item_Data						iso_trans.tt_spe_module_data_item_data
		,@tvp_Item_Ancestor					iso_trans.tt_spe_module_data_item_ancestor
		,@tvp_Item_Checklist				iso_trans.tt_spe_module_data_item_checklist
		,@tvp_SourceId						iso_core.tt_sourceid_import	

		,@FieldList							iso_bespoke.tt_FieldList

		,@EmailBodyFields					iso_bespoke.tt_EmailBodyFields
		,@EmailBodyCustomFields				iso_bespoke.tt_EmailBodyCustomFields
		,@EmailOtherContent					iso_bespoke.tt_EmailOtherContent
		,@EmailUsers						iso_bespoke.tt_EmailUsers
			
        ,@Debug                             bit
        ,@AddOrEdit                         bit
        ,@SaveDefaults                      bit
        ,@SkipEvents                        bit
        ,@InLineEdit                        bit
 
        ,@TvpOrImport                       bit
        ,@BatchId                           int
         
        ,@DebugTime_Start                   datetime
        ,@DebugTime_End                     datetime
 
        ,@SkipMaterialization               bit                 --  Not applicable from v4.12 onwards
        ,@RebuildSource                     int                 --  Not applicable from v4.12 onwards
 
    --  Use as needed
        ,@OperationId_Insert                uniqueidentifier    =   'AF0A6A0E-1335-4E5C-A9E0-9321999FF9B8'
     
    --  ,@StateVisibleId_Active             uniqueidentifier    =   '7708B71B-F0D7-4ABF-99B9-81EAFC9286FE'
     
    --  ,@UserTemplateId_LineManager        uniqueidentifier    =   '38288667-36E3-40E4-AED0-B9B6F54A7C72' 
;
 
drop table if exists #t_Data_Table;    
drop table if exists #t_Calculate_Row_Number;
drop table if exists #t_SourceToDestinationIdsForTemplate;
drop table if exists #t_SourceToDestinationIdsNewTemplate;
                                                         

drop table if exists #t_ControlMapping;
drop table if exists #t_ChangedValues;

/*  *** If you need to use the import proc, a process flow id must be specified per record.
        The standard code section further below uses the Id associated with the default phase number 2 per module
        If you need to specify a custom process flow id, depending on the record status, add a ProcessFlowId column to #t_Data_Table
        and modify the standard code section to use this column instead of the default 
*/

create table #dataFilter (
	id int identity (1, 1)
	,[site] uniqueidentifier -- approval management - site
	,[title] nvarchar(255) -- approval management / approval - title 
	,[approvalReferenceNumber] nvarchar(255) -- approval management / approval - reference number
	,[approvalType] uniqueidentifier -- approval management / approval - type
	,[status] uniqueidentifier -- approval management / approval - status
	,[issuedStartDate] datetime2 -- approval management / approval - issued start date
	,[issuedEndDate] datetime2 -- approval management / approval - issued end date
	,[expiryStartDate] datetime2 -- approval management / approval - expiry start date
	,[expiryEndDate] datetime2 -- approval management / approval - expiry end date
	,[obligationReferenceNumber] nvarchar(255) -- approval management / approval / obligation - reference number
	,[obligationType] uniqueidentifier-- approval management / approval / obligation - type
	,[obligationRiskSource] uniqueidentifier-- approval management / approval / obligation - risk source
	,[obligationTopic] uniqueidentifier -- approval management / approval / obligation - topic
	,[obligationStartPeriod] datetime2 -- approval management / approval / obligation - start period
	,[obligationEndPeriod] datetime2 -- approval management / approval / obligation - end period

)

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
	,SkipEvent								int						--	Specify if you want to skip events on the record getting created or updated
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
	,IsUrl									bit						--	Specifiy 1 when insertingo a URL in a Link Control
	,HyperlinkTitle							nvarchar(max)			--	Specify only for uploading attachments	
	,LanguageId								uniqueIdentifier		--	Specify only for translatable fields
	,FileId									uniqueIdentifier		--	FileId
	,FileId_Secondary						uniqueIdentifier		--	FileId_Secondary
);

 
create table #t_Calculate_Row_Number
(
     ReferenceId                            uniqueIdentifier                               
    ,InstanceId                             uniqueIdentifier
    ,CalculateRowNumber                     int
);

create table #t_SourceToDestinationIdsForTemplate
(
	 SourceInstanceId						uniqueidentifier
	,SourceModuleDefinitionId				uniqueidentifier
    ,DestinationMOduleDefinitioId			uniqueidentifier
);

create table #t_SourceToDestinationIdsNewTemplate
(
	 SourceInstanceId						uniqueidentifier
	,SourceModuleDefinitionId				uniqueidentifier
    ,DestinationMOduleDefinitioId			uniqueidentifier
);

create table #t_ControlMapping
(
	SourceInstanceId						uniqueidentifier
	,SourceModuleDefinitionId				uniqueidentifier
	,SourceIsTranslatable					bit
	,DesitinationInstanceId					uniqueidentifier
	,DestinationModuleDefinitionId			uniqueidentifier	
	,DestinationIsTranslatable				bit
	,index idx__t_ControlMapping__Clstrd clustered
	(
		SourceInstanceId
		,SourceModuleDefinitionId
	)
);

create table #t_ChangedValues
(
	ModuleDefinitionId						uniqueIdentifier
	,LanguageId								uniqueIdentifier
	,PreviousValue							nvarchar(4000)
	,PreviousHierarchyLevel					int
	,CurrentValue							nvarchar(4000)
	,CurrentHierarchyLevel					int
	,index idx__t_ChangedValues__ModuleDefinitionId nonclustered
	(
		ModuleDefinitionId
	)
);
/*  =============================================================================================================================================================
                                                            Standard Variable & Table Declarations - END
    =============================================================================================================================================================   */
 
 
/*  =============================================================================================================================================================
    MODIFY:                                                             EVENT CONFIG - START
    =============================================================================================================================================================   */
select   @Debug                             =	1   --  1 = Debug								| 0 = Execute 
        ,@SaveDefaults                      =   1   --  1 = Auto-add fields with default values | 0 = Manually populate fields which have default values assigned
        ,@SkipEvents                        =   1   --  1 = Additional events are not triggered | 0 = Trigger additional events
        ,@TvpOrImport                       =   0   --  0 = Use standard TVP proc               | 1 = Use Import proc   

    /*  Set @InLineEdit = 1 only under the following two conditions:
        1)  this SQL event runs on a sub-module and can be triggered on its parent module via in-line edits in the sub-module table
        2)  this SQL event updates a field on the parent record.

        This will set columns eventinstanceid and eventrecordid = null in the tvp / import header table so that the front-end will refresh the parent record
        on save of the sub-module record                                                                                                                            */         
        ,@InLineEdit                        =   0   --  0 = No inline edit                      | 1 = In-line edit
 
        -- Source rebuild options - Not applicable for v4.12 onwards    -----------------------------------------------------------------------------------------
 
        ,@SkipMaterialization               =   0   --  1 = Don't rebuild data sources          | 0 = Rebuilds data sources as TVP or Import proc is fired
                         
/*If Post v4.12 change to 2 so this can be skipped*/

        ,@RebuildSource                     =   2   --  If 1 and @SkipMaterialization = 1, then will build the sources separately
                                                    --  If 2 and @SkipMaterialization = 1, then will build the sources from a schedule event/job         
        ---------------------------------------------------------------------------------------------------------------------------------------------------------
     
        ,@DebugTime_Start                   =   getdate()
;
 
 
if  @TvpOrImport = 1
begin
    select  @BatchId                        =   isnull  (   (   select  max(i.batchid)
                                                                from    iso_trans.t_import_item i
                                                            ), 0
                                                        ) + 1
    print   concat('BatchId - ', @BatchId)
end
;
/*  =============================================================================================================================================================
    MODIFY:                                                             Event Config - END
    =============================================================================================================================================================   */
 
 
/*  =============================================================================================================================================================
    STANDARD:                                                   GET USER AND LANGUAGE INFO - START
    =============================================================================================================================================================   */
--  Shred Xml passed to the event by the platform to get user info required for the platform proc
select   @SessionUserId                 =   (   select  f.[value]
                                                from    iso_core.fn_inline_xpath_uuid(x.d.[value](N'@sessionuserid',    N'nvarchar(max)')) f
                                            )
        ,@SessionId                     =   (   select  f.[value]
                                                from    iso_core.fn_inline_xpath_uuid(x.d.[value](N'@sessionid',        N'nvarchar(max)')) f
                                            )
        ,@ProxyUserId                   =   (   select  f.[value]
                                                from    iso_core.fn_inline_xpath_uuid(x.d.[value](N'@proxyuserid',      N'nvarchar(max)')) f
                                            )
from    @xml.nodes(N'//iso') x(d)
;
 
--  Shred Xml passed to the event by the platform to get the LanguageId. If not found, use the default language of the user
select  @LanguageId                     =   isnull  (   (   select  top 1
                                                                    (   select f.value
                                                                        from iso_core.fn_inline_xpath_uuid(x.d.value(N'@languageid', N'nvarchar(max)')) f
                                                                    )
                                                            from    @xml.nodes(N'//iso') x(d)
                                                        )
                                                        ,(  select  l.languageid
                                                            from    iso_core.fn_inline_language(@SessionUserId) l
                                                        )
                                                    )
;  
/*  =============================================================================================================================================================
    STANDARD:                                                   Get User And Language Info - END
    =============================================================================================================================================================   */
 
 
/*  =============================================================================================================================================================
    MODIFY:                                                 CUSTOM VARIABLE & TABLE DECLARATIONS - START
    =============================================================================================================================================================   */
 
/*  List the relevant module instance hierarchies involved in this SQL event here
    -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------
    Hierarchy           ModuleInstanceID                        InstanceName							ModuleID                                ModuleName
    -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------
	/2522/2523/			D9A04C2F-7393-4DA9-85AF-61DD6A934430	Permits									885D6E43-98F7-4AA5-9DB1-DCF95A756894	Permits
	
    -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------
 
 
                                                    Abbreviations or Acronyms used for module instances
                                                    ---------------------------------------------------
                                                    Acronym     Module Instance
                                                    ---------------------------------------------------
                                                    p			Permits
																										  
 
                                                    ---------------------------------------------------
*/
 
declare  -- Add / Remove variables or sections as needed
 
       ------------------------------------------------------------------------------------------------------------------
       --                                          Module / Instance Variables
	--Module and recordinformation
       -----------------------------------------------------------------------------------------------------------------
	--Modules

	@ModuleID  								    uniqueidentifier	=	N'E8E80D81-4C42-4861-B68F-C4FB21FEE2D3'	--Approval Assessment Planner
    ,@ModuleID_approvers                        uniqueidentifier    =   N'C62A7C87-A776-47F2-8430-146F17E96FAA'
    ,@ModuleID_actions	                        uniqueidentifier    =   N'7D8CFA94-C4C6-4895-B130-B5DB927422A7'
	,@ModuleID_reopenlog						uniqueidentifier	=	N'5F8CAD19-01AE-46F8-A2D8-1C71ABB841BD'

	 --Instances
	,@InstanceID						        uniqueidentifier	=	N'A90326BF-DBB9-4F7A-8D3C-FD35CE1AE669'	--Approval Assessment Planner
	,@InstanceID_approvers                      uniqueidentifier    =   N'C353DBEE-E45B-4E86-9301-EA4C54D10246'
	,@InstanceID_actions						uniqueidentifier	=	N'828BCCC4-FC5B-4B92-8ED1-0492E7259CE6'
	,@InstanceID_reopenlog						uniqueidentifier	=	N'68239107-C5CC-4678-BB40-A954ACC7D72C'

	--Record Information
    ,@RecordID						            uniqueidentifier	=	@recordid_event
	,@RecordNumber					            int
	,@RecordDv 							        datetime2(3)
    ,@newid                                     uniqueidentifier
    ,@processFlow                               uniqueidentifier       
    ------------------------------------------------------------------------------------------------------------------
    --                                          Module Definition Variables
	--Field Name to use during query - Moduledefinition
    ------------------------------------------------------------------------------------------------------------------

	,@ModDef_aa_ActiveObligationEndPeriod		uniqueidentifier	= '68F045E7-5EE9-4273-9B77-E2C5080CCC10' --Active obligation end period  ctrl type: (calendar) 
	,@ModDef_aa_ActiveObligationStartPeriod		uniqueidentifier	= 'C0129803-41F4-434F-AEA6-05CEE8AB4690' --Active obligation start period  ctrl type: (calendar) 
	,@ModDef_aa_ApprovalExpiryEndDate			uniqueidentifier	= '67567565-887D-40BD-BBEA-FBCF51224EA1' --Approval expiry end date  ctrl type: (calendar) 
	,@ModDef_aa_ApprovalExpiryStartDate			uniqueidentifier	= '4E90DFE6-5729-44E7-9A56-CF0CD1EFB762' --Approval expiry start date  ctrl type: (calendar) 
	,@ModDef_aa_ApprovalIssuedEndDate			uniqueidentifier	= 'F55880A5-EB61-4CAD-BF79-E5A4A666FE7C' --Approval issued end date  ctrl type: (calendar) 
	,@ModDef_aa_ApprovalIssuedStartDate			uniqueidentifier	= '8A622332-63E9-4FA0-812E-84A689043966' --Approval issued start date  ctrl type: (calendar) 
	,@ModDef_aa_ApprovalObligation				uniqueidentifier	= '39B06DF8-D7BD-4300-80EA-2AAB0CED7CDB' --Approval obligation  ctrl type: (dropdown - multiselect) src: FEDFDCFB-89C5-4626-8CD9-0F0104645299 module_source  Approvals Obligation reference 
	--,@ModDef_aa_ApprovalObligation				uniqueidentifier	= '70B7B6D3-E301-4BCD-ABC6-7006FC7E2664' --Approval obligation  ctrl type: (dropdown) src: A4DA691B-B7B2-406A-A535-7D4F9B92A5B9 user_defined_source  Yes / No (1/0) 
	,@ModDef_aa_ApprovalReferenceNumber			uniqueidentifier	= '2FEF4599-A554-45D3-9F58-1D131BAC27BE' --Approval reference number  ctrl type: (textbox_nvarchar) 
	,@ModDef_aa_ApprovalStatus					uniqueidentifier	= '54EE5D92-99E5-4349-AF0F-93C91F68B237' --Approval status  ctrl type: (dropdown) src: D8BFAA5C-6337-4B76-93B7-10147DE8B220 user_defined_source  GCCA - Approval status 
	,@ModDef_aa_ApprovalTitle					uniqueidentifier	= 'B8298AFC-2BD3-49FF-96F8-C65D97914196' --Approval title  ctrl type: (textbox_nvarchar) 
	,@ModDef_aa_ApprovalType					uniqueidentifier	= '57060609-C369-4F1A-B067-024740E1EAFB' --Approval type  ctrl type: (dropdown) src: 2EFF701A-95D4-46D8-9BC6-4B20493F0FAE user_defined_source  GCAA - Approval type 
	,@ModDef_aa_Checkbox1						uniqueidentifier	= '762713AE-B616-4D34-8BFE-86FE4A5E796D' --Checkbox 1  ctrl type: (checkbox) 
	,@ModDef_aa_FilterRecordFlag				uniqueidentifier	= 'F084114A-DC5F-45A2-95F8-0870B642B814' --Filter record flag  ctrl type: (checkbox) 
	,@ModDef_aa_LinkToRiskAssessment			uniqueidentifier	= '9B5C40A0-9330-40CA-82EA-F5ADBF14CBFA' --Link to Risk Assessment  ctrl type: (dropdown) 
	,@ModDef_aa_ObligationReferenceNumber		uniqueidentifier	= 'DBAF3864-1F35-47F5-BAAA-272F9DA5821E' --Obligation reference number  ctrl type: (textbox_nvarchar) 
	,@ModDef_aa_ObligationStatus				uniqueidentifier	= '0D2E6E4B-9567-4E9F-847F-79077EF293D6' --Obligation status  ctrl type: (dropdown) src: DC8AA3EA-3D14-4797-BEFF-281944ED45EE user_defined_source  Active / Archived 
	,@ModDef_aa_ObligationTopic					uniqueidentifier	= 'E1D5BFE3-CA92-444D-B60E-7711BF1B0866' --Obligation topic  ctrl type: (dropdown) src: 12378E4C-2874-41B5-BB0A-21DA6B74ADF4 user_defined_source  GCAA - Approval Obligation topics 
	,@ModDef_aa_ObligationTriggered				uniqueidentifier	= '5ED2160C-4547-43FB-9F63-7139E1AA58F0' --Obligation triggered?  ctrl type: (dropdown) src: A4DA691B-B7B2-406A-A535-7D4F9B92A5B9 user_defined_source  Yes / No (1/0) 
	,@ModDef_aa_ObligationType					uniqueidentifier	= 'E47B361C-2B8E-469B-9198-B7C31322C9FB' --Obligation type  ctrl type: (dropdown) src: B42A9940-8560-4646-A81F-E39E34DF1CAA user_defined_source  GCAA - Approval Obligation type 
	,@ModDef_aa_RiskSource						uniqueidentifier	= '62495A74-A8F5-44E7-B381-B65ED6BDCAA0' --Risk source  ctrl type: (dropdown) src: A8AA761F-094B-4449-965B-EA052D73BD13 module_source  Core - Risk Sources 
	,@ModDef_aa_Site							uniqueidentifier	= '83E238BE-7249-488B-B166-D112FF35BEED' --Site  ctrl type: (dropdown) src: CCBF511A-4701-4AE2-8C41-17AC3CC1900E system_source  LevelList 
	,@ModDef_aa_Status							uniqueidentifier	= 'DC675362-8BFB-4901-B7C2-E69C4555C62F' --Status  ctrl type: (dropdown) src: F51062FC-05B8-42E8-9B29-7CFD52D1E775 user_defined_source  Active / Inactive 
	
	,@ModDef_ap_AssurancePlanPeriodStartDate    uniqueidentifier    =   '63B8D81A-CBB5-4D59-8ADE-21513C3B7B05'
	,@ModDef_ap_AssurancePlanPeriodEndDate      uniqueidentifier    =   'FEB0FF6D-5BAA-4AC1-A386-F9C4690DEFA0'
    ,@ModDef_ap_AssurancePlanStatus             uniqueidentifier    =   '646748D4-B0FE-4A1A-9ABC-7EA048286D69'
    ,@ModDef_ap_RecordProgressStatus            uniqueidentifier    =   'DD6BD856-3C1B-42C4-9C59-6B3F4857FF94'
    ,@ModDef_ap_Approvers                       uniqueidentifier    =   '07973A34-A50D-42DE-BBA6-7509A4125C5D'
	,@ModDef_ap_ReadyForClosure					uniqueidentifier	=	'3CCD8D17-45FE-43F2-AF36-F7930DB2C3AA'
	,@ModDef_ap_ReasonForReopen					uniqueidentifier	=	'CCF058A4-4D15-4152-A4F4-B76833AA92F3'
	,@ModDef_ap_SupportingDocumentReopen		uniqueidentifier	=	'0E75DC83-9603-4DB8-82DB-431FC038D8EA'
	,@ModDef_ap_ReApprovalRequired				uniqueidentifier	=	'C05966E2-59EE-4A3B-B49E-79F027276E79'

    ,@ModDef_ap_hiddenReopen                    uniqueidentifier    =   '497DEE5C-3C4A-4E2B-95DC-AAFD6C6B3DFB'
    ,@ModDef_ap_ReOpenRecordFlag                uniqueidentifier    =   'C386F4CD-E5A1-4FB5-BDEE-5AE2C811A488'
    ,@ModDef_ap_ApprovalRecordFlag              uniqueidentifier    =   'C4D3C9B0-DF34-4DB1-8299-0F95733C31A3'
    ,@ModDef_ap_CancelRecordFlag                uniqueidentifier    =   'D7F42F5C-C76B-4526-9CAF-518CF56A9D12'
	,@ModDef_ap_CloseRecordFlag					uniqueidentifier	=	'092E639D-980A-4AE5-8670-B4BD483EE2AB'
	,@ModDef_ap_OpenActionExists				uniqueidentifier	=	'ED774951-BD91-4A6D-82A7-57CD4227987F'

	,@ModDef_ap_hiddenApprovalResult			uniqueidentifier	=	'35F03FAD-2E14-4E3F-BFC6-71D8F9B6325E'
	,@ModDef_ap_ReadyForApproval				uniqueidentifier	=	'8B0AC183-8C79-4B03-A35F-85D0F7AE467D'
	,@ModDef_ap_ClosedDate						uniqueidentifier	=	'E0CE7E35-7648-4ACF-BF9F-358558ED4867'
	,@ModDef_ap_ClosedBy						uniqueidentifier	=	'53A0EC01-CD51-4643-BEF8-A90192D60073'

    ,@ModDef_apa_Approvers                      uniqueidentifier    =   '31718CAB-12E9-46F6-9D7A-B1C935A81D22'

	,@ModDef_rol_UpdatedFieldName				uniqueidentifier	=	'E31F16F2-AA14-45D2-B9D1-79399C44DB92'
	,@ModDef_rol_Date							uniqueidentifier	=	'8191018F-9F26-47CD-AE93-C7EB6C3A3BD8'
	,@ModDef_rol_NewValue						uniqueidentifier	=	'1292E60F-C4EA-48FD-A28E-6033868F6371'
	,@ModDef_rol_OldValue						uniqueidentifier	=	'D4F1A5B7-FDB3-4C91-8BA6-92368F68F482'
	,@ModDef_rol_ReOpeningAndClosingDetails		uniqueidentifier	=	'2D89DF0A-F47A-472A-9C94-68123A37337C'
	,@ModDef_rol_AmendedBy						uniqueidentifier	=	'55552A92-70A2-40CA-B584-46B9C6037C06'
	,@ModDef_rol_SupportingDocument				uniqueidentifier	=	'C0F05C8D-B312-4B50-8660-C65988013F0E'


	,@ModDef_ac_actionstatus                                    uniqueidentifier    =   'FEEDA1FF-BDED-41F2-A970-81E75BE28850' -- Action status
	
	------------------------------------------------------------------------------------------------------------------
    --                                          Source Variables
    ------------------------------------------------------------------------------------------------------------------
	,@SrcId_RecordProgressStatus				uniqueidentifier	=	N'12B37D04-3BB6-4612-A202-0828367F5B73'
    ------------------------------------------------------------------------------------------------------------------
    --                                          Source Definition Variables
	--Actual source ID's - Source Column ID
    ------------------------------------------------------------------------------------------------------------------
	,@SrcItemId_yesno_yes						uniqueidentifier	=	N'14F2FBA0-4B57-42AA-9CBA-F1D9C372D3E6'
	,@SrcItemId_yesno_no						uniqueidentifier	=	N'E4DB7081-5761-4AE9-B28E-2F709771E997'
    ------------------------------------------------------------------------------------------------------------------
    --                                          Data Field Variables / Other
	--All values that needs to be used - Data from table into varriable
       ------------------------------------------------------------------------------------------------------------------
    ,@SrcItemId_activeinactive_active           uniqueidentifier    =   N'5868055a-5368-4f65-b9df-c6220408fb8c'
    ,@SrcItemId_activeinactive_inactive         uniqueidentifier    =   N'396a9071-2420-4f72-a986-171091d0c3ba'	
    ------------------------------------------------------------------------------------------------------------------
    --                                          Source Definition Variables
	--Actual source ID's - Source Column ID
    ,@SrcItemId_progressStatus_InProgress       uniqueidentifier    =   N'9a76a957-e8c1-402c-a038-f1ae804119bb'
    ,@SrcItemId_progressStatus_AwaitingApproval uniqueidentifier    =   N'b2b67cbf-dde3-48c2-a432-1cef5446dd1b'
    ,@SrcItemId_progressStatus_ReviewedRFI      uniqueidentifier    =   N'f3ecc1ff-4ef6-4b2c-8d4c-f7d18c5bdda5'
    ,@SrcItemId_progressStatus_Rejected         uniqueidentifier    =   N'0104f55e-a188-45af-96fb-4b4818777eb0'
    ,@SrcItemId_progressStatus_Approved         uniqueidentifier    =   N'e15aed0e-818c-494c-94c8-4cb393e7081e'
    ,@SrcItemId_progressStatus_Closed           uniqueidentifier    =   N'e7b334f6-94e2-4607-917b-cf7c079be4f7'
    ,@SrcItemId_progressStatus_Reopened         uniqueidentifier    =   N'fdd06bfd-65a8-4241-a88a-8810c8739377'
    ,@SrcItemId_progressStatus_Cancelled        uniqueidentifier    =   N'faa3bdb8-9d19-46c8-adbf-5584cc771218'
    ------------------------------------------------------------------------------------------------------------------
    ------------------------------------------------------------------------------------------------------------------
    --                                          User-defined Source Item Variables
	--value_uniqueidentifier - Actual values for yes and no
       ------------------------------------------------------------------------------------------------------------------
       
    ,@SrcItemId_ActionStatus_NotStarted         uniqueidentifier    =   N'411fdc48-65ed-4c2f-9736-8328a2e08a10'  
    ,@SrcItemId_ActionStatus_InProgress         uniqueidentifier    =   N'eea9995b-703d-42d7-aefb-bab92e77f591'       
    ,@SrcItemId_ActionStatus_AwaitingSignOFf    uniqueidentifier    =   N'ce204a31-40c0-46e0-9078-efd2d6d372d1'
    ,@SrcItemId_ActionStatus_Completed          uniqueidentifier    =   N'c644fc8b-ac46-47a1-b6ef-798b6a535f06'
    ,@SrcItemId_ActionStatus_Cancelled          uniqueidentifier    =   N'aa06a0d9-9fce-4a66-b393-4f0bc7af4a74'

	,@SrcItemId_ApprovalResult_AwaitingApproval uniqueidentifier	=	'db41f7b5-c224-4c1d-af10-1de3c7814f44'
	,@SrcItemId_ApprovalResult_Approved			uniqueidentifier	=	'7214540a-52c9-4a67-8561-66bdd1c6d371'
	,@SrcItemId_ApprovalResult_Review			uniqueidentifier	=	'c3a32857-5120-4b52-b61d-61f439191cb6'
	,@SrcItemId_ApprovalResult_Rejected			uniqueidentifier	=	'ba512677-0f7e-4e07-a7c8-4b400ca12d75'
	,@SrcItemId_ApprovalResult_Cancelled		uniqueidentifier	=	'46520ebe-44cf-4f7d-bbef-82da3a620d38'
    ------------------------------------------------------------------------------------------------------------------
    --                                          Data Field Variables / Other
	--All values that needs to be used - Data from table into varriable
    ------------------------------------------------------------------------------------------------------------------
    ,@processFlow_Add                           uniqueidentifier    =   N'21D1B44D-F95D-4E78-916B-83ACC5E99EC1'
    ,@processFlow_InProgress                    uniqueidentifier    =   N'7A027813-5A49-41A9-82E9-D5925FE35EE8'
    ,@processFlow_Approval                      uniqueidentifier    =   N'FC1F5320-EEFF-4A41-8F40-2E6D0B9B10CF'
    ,@processFlow_Active                        uniqueidentifier    =   N'ECE95157-B734-4FCE-BCDB-A3ADCDA9F956'
    ,@processFlow_Closed                        uniqueidentifier    =   N'4F18DC9A-09CF-4474-AF23-B64F62DE1451'
    ,@processFlow_Cancelled                     uniqueidentifier    =   N'5A84B8EC-49F8-4906-A24B-230B2FD581E8'

	,@int_cr_filterRecordFlag				    int
	,@int_cr_cancelRecordFlag                   int
	,@int_cr_actionexists						int
    ,@int_cr_openActionCount					int
	,@int_cr_totalActionCount					int
	,@int_cr_reOpenRecordFlag					int
	,@int_cr_closeRecordFlag					int
	,@int_cr_hiddenReopen						int	
	,@id_cr_hiddenApprovalResult				uniqueidentifier	
	,@int_cr_readyForApproval					int
	,@int_pv_filterRecordFlag					int
	,@int_pv_reOpenRecordFlag					int
	,@int_pv_closeRecordFlag					int
	,@int_pv_approvalRecordflag                 int
    ,@int_pv_cancelRecordflag                   int
	,@int_pv_hiddenReopen						int
	,@id_pv_hiddenApprovalResult				uniqueidentifier
	

	-- ReOpen records 
	,@text_reasonForReopen						nvarchar(255)
	,@text_recordProgressStatus					nvarchar(255)
	,@text_ReapprovalRequired					nvarchar(255)
	,@id_supportinDocumentReopen				uniqueidentifier
;

/*  =============================================================================================================================================================
                                                            Custom Variable & Table Declarations - END
    =============================================================================================================================================================   */
select  @AddOrEdit						=		cast(isnull(count(m.id), 0) as bit)	--	1 = Add	|	0	=	Edit
from 	iso_trans.t_module				m
join	iso_trans.t_module_audit		ma
on		ma.id							=		m.id
and		ma.dv							=		m.dv
and		ma.operationid					=		@OperationId_Insert
where	m.id							=		@recordid_event
and		m.instanceid					=		@instanceid_event
;

insert into @FieldList ( ModuleDefinitionId )
values 
    (@ModDef_aa_FilterRecordFlag)

--Gets any changes from the fields listed in the @FieldList table
insert into #t_ChangedValues
exec iso_bespoke.GetChangedPreviousValues
		@InstanceId							=		@InstanceID
		,@RecordId							=		@RecordId
		,@FieldList							=		@FieldList

--	Leave this section. This is for translation.
--	Checking if source and destination are translatable fields
update	cm
set		SourceIsTranslatable				=		isnull(ic_tmd_s.translatable, 0)
from	#t_ControlMapping					cm
join	iso_core.t_module_definition		ic_tmd_s
on		ic_tmd_s.id							=		cm.SourceModuleDefinitionId
;

update	cm
set		DestinationIsTranslatable			=		isnull(ic_tmd_d.translatable, 0)
from	#t_ControlMapping					cm
join	iso_core.t_module_definition		ic_tmd_d
on		ic_tmd_d.id							=		cm.DestinationModuleDefinitionId
;

select 
	@int_pv_filterRecordFlag = PreviousValue
from #t_ChangedValues
where ModuleDefinitionId = @ModDef_aa_FilterRecordFlag
/*  =============================================================================================================================================================
    MODIFY:                                                 ADD YOUR EVENT CODE HERE - START                       
    =============================================================================================================================================================   */
insert into #t_SourceToDestinationIdsForTemplate
values (@InstanceID, @ModDef_ap_Approvers, @ModDef_apa_Approvers)

select 
    @recordnumber = m.recordnumber
    ,@recorddv = m.dv
    
    ,@processFlow = m.processflowid

    ,@int_cr_filterRecordFlag = md1.value_bit 
from iso_trans.t_module m 
left join iso_trans.t_module_data md1 -- Filter Record
on md1.recordid = m.id
and md1.moduledefinitionid = @ModDef_aa_FilterRecordFlag
where m.id = @recordid


if	@debug = 1
begin
    select
        @RecordNumber as  '@RecordNumber_a'
        ,@recorddv as  '@Dv_a'

        ,@processFlow as '@processFlow'

        ,@int_cr_filterRecordFlag as '@@int_cr_filterRecordFlag'
        ,@int_pv_filterRecordFlag as '@@int_pv_filterRecordFlag'

        
end

/*------------------------------------------------------------------------------------------------------------------------------------------------------
    Case 1 - Ready for approval 
        Check - Approval record flag = 1
                Previous approval record flag = 0 or null
-------------------------------------------------------------------------------------------------------------------------------------------------------- */
if @int_cr_filterRecordFlag = 1 
and (@int_pv_filterRecordFlag is null or @int_pv_filterRecordFlag = 0)
begin 

	select 'lets filter this shit'


	select 
		*
	from iso_trans.t_module m




	/*
	set @newid = NEWID();
    
    insert into #t_Data_Table
	(
		ReferenceId, InstanceId, ModuleId, RecordId, RecordNumber, Dv, SkipEvent
		,RowNumber
		,Anc_ReferenceId, Anc_InstanceId, Anc_RecordId, Anc_RecordNumber, Anc_RowNumber
		,ModuleDefinitionId
		,[Value]
		,HierarchyLevel
		,LanguageId
	)
    select	@newid, @InstanceID_approvers, @ModuleID_approvers, null, null, null, 0
			,null
			,@RecordID, @InstanceID, @RecordID, @RecordNumber ,null
			,sd.DestinationMOduleDefinitioId
			,coalesce(
				iif(ic_tmd.translatable = 1, mptl_d1_t.value_nvarchar,  mptl_d1.value_nvarchar)
				,cast(mptl_d1.value_uniqueidentifier as nvarchar(100))
				,cast(mptl_d1.value_decimal as nvarchar(500))
			)
			,mptl_d1.hierarchy_level
			,@LanguageId
	from iso_trans.t_module mptl

	left join iso_trans.t_module_data mptl_d1   
	on mptl_d1.recordid						    	    	=		mptl.id
	and mptl_d1.moduledefinitionid				    		in		(
                                                                        @ModDef_ap_Approvers                  
                                                                    )
	left join iso_trans.t_module_data_translation mptl_d1_t
	on mptl_d1_t.moduledataid							    =		mptl_d1.id
	left join #t_SourceToDestinationIdsForTemplate sd
	on sd.SourceInstanceId								    =		mptl.instanceid
	and sd.SourceModuleDefinitionId						    =		mptl_d1.moduledefinitionid
	left join iso_core.t_module_definition ic_tmd
	on ic_tmd.id								    		=		mptl_d1.moduledefinitionid
	where	mptl.instanceid									=		@InstanceID
	and		mptl.id											=		@recordid_event
    union all
    select	@recordid, @InstanceID, @ModuleID, @recordid, @RecordNumber, @recorddv, 1
            ,@RecordNumber
			,null, null, null, null, null
			,@ModDef_ap_ApprovalRecordFlag
			,cast(0 as nvarchar(500))
			,null
			,@LanguageId
    union all
    select	@recordid, @InstanceID, @ModuleID, @recordid, @RecordNumber, @recorddv, 1
            ,@RecordNumber
			,null, null, null, null, null
			,@ModDef_ap_RecordProgressStatus
			,cast(@SrcItemId_progressStatus_AwaitingApproval as nvarchar(500))
			,null
			,@LanguageId
    ;
	*/
end 

/*  =============================================================================================================================================================
    MODIFY:                                                 Add your event code here - END
    =============================================================================================================================================================   */
 
/*	=============================================================================================================================================================
	STANDARD:													PREPARE TVP TABLES - START
	=============================================================================================================================================================	*/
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
			,dt.SkipEvent								as	skipevent

			,case @InLineEdit
				when 0	then	@instanceid_event
						else	null
			 end										as	eventinstanceid
			
			,case @InLineEdit
				when 0	then	@recordid_event
						else	null
			 end										as	eventrecordid
			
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
			,fileid
			,fileid_secondary
			,languageid
			,[row]
	)
	select	 null										as	id
			,dt.ModuleDefinitionId						as	moduledefinitionid
			,mdt.label									as	identifier
			,dt.IsUrl									as	isurl
			,dt.HyperlinkTitle							as	hyperlink_title
			,dt.[Value]									as	[value]
			,dt.HierarchyLevel							as	hierarchy_level
			,dt.FileId									as	fileid
			,dt.FileId_Secondary						as	fileid_secondary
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

	-- if	(	select	count(1)
	-- 		from	@tvp_Item						i
	-- 		inner join
	-- 				iso_core.t_module				m
	-- 		on		m.id							=	i.moduleid
	-- 		and		isnull(m.checklistmodule, 0)	=	1
	-- 		where	i.checkliststatusid				is	null
	-- 	)											>	0
	-- begin
	-- 	;throw 50002, 'ChecklistStatusId has not been specified for a checklist module in the tvp header table', 1;
	-- 	return;		
	-- end

	if	(	select	count(1)
			from 	@tvp_Item_Data					id
			inner join
					iso_core.t_module_definition	md
			on		md.id							=	id.moduledefinitionid
			and		md.translatable					=	1
			and		id.languageid					is	null
		)											>	0
	begin
		;throw 50003, 'LanguageId has not been specified for a translatable field in the tvp data table', 1;
		return;		
	end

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
			,pf.id										as	processflowid		--	You have to specify process flow when using import proc
			,dt.RecordId								as	id
			,dt.ModuleId								as	moduleid
			,dt.InstanceId								as	instanceid
			,isnull(dt.RecordNumber, 0)					as	recordnumber
			,dt.Dv										as	dv
			,dt.RowNumber								as	[row]
			,dt.SkipEvent								as	skipevent
			
			,case @InLineEdit
				when 0	then	@instanceid_event
						else	null
			 end										as	eventinstanceid
			
			,case @InLineEdit
				when 0	then	@recordid_event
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
			,fileid
			,fileid_secondary
			,languageid
			,[row]
	)
	select	 @BatchId									as	batchid			
			,null										as	id
			,dt.ModuleDefinitionId						as	moduledefinitionid
			,mdt.label									as	identifier
			,dt.IsUrl									as	isurl
			,dt.HyperlinkTitle							as	hyperlink_title
			,dt.[value]									as	[value]
			,dt.HierarchyLevel							as	hierarchy_level
			,dt.FileId									as	filedid
			,dt.FileId_Secondary						as	filedid_secondary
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
	if		@InLineEdit								=	0
	and	(	select	count(1)
			from	iso_trans.t_import_item			i
			where	(
						i.eventinstanceid			is	null 
					or	i.eventrecordid				is	null
					)
			and		i.batchid						=	@BatchId
		)											>	0
	begin
		;throw 50001, 'Event InstanceId or RecordId has not been populated in the import header table', 1;
		return;		
	end

	--if	(	select	count(1)
	--		from	iso_trans.t_import_item			i
	--		inner join
	--				iso_core.t_module				m
	--		on		m.id							=	i.moduleid
	--		and		isnull(m.checklistmodule, 0)	=	1
	--		where	i.checkliststatusid				is	null
	--	)											>	0
	--begin
	--	;throw 50002, 'ChecklistStatusId has not been specified for a checklist module in the import header table', 1;
	--	return;		
	--end

	--if	(	select	count(1)
	--		from 	iso_trans.t_import_item_data	id
	--		inner join
	--				iso_core.t_module_definition	md
	--		on		md.id							=	id.moduledefinitionid
	--		and		md.translatable					=	1
	--		and		id.languageid					is	null
	--	)											>	0
	--begin
	--	;throw 50003, 'LanguageId has not been specified for a translatable field in the import data table', 1;
	--	return;		
	--end

	--if	(	select	count(1)

	--		from	(	select	row_number() over (partition by id.[row], id.moduledefinitionid order by id.[row]) as RowNumber

	--					from 	iso_trans.t_import_item_data	id
	--					inner join
	--							iso_core.t_module_definition	md
	--					on		md.id							=	id.moduledefinitionid
	--					and		isnull(md.multiselect,	0)		=	0
	--					and		isnull(md.translatable,	0)		=	0
	--					and		md.controltypeid				<>	'AA36D8AE-9779-48E5-8ACF-BE8707E0BC5B'
	--				)	a
	--		where		a.RowNumber								>	1
	--	)														>	0
	--begin
	--	;throw 50004, 'There is a duplicate RowNumber / ModuleDefinitionId combination for a single-select non-translatable field in the import data table', 1;
	--	return;		
	--end
	--	Sanity Checks END	-------------------------------------------------------------------------------------------------------------------------------------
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
		
		set @DebugTime_End = getdate();
		
		print concat('End - ', datediff(millisecond, @DebugTime_Start, @DebugTime_End));
	end
	--	@Debug = 0
end
--	if	(select count(1) from @tvp_Item) > 0
--	or	(select count(1) from iso_trans.t_import_item where batchid = @BatchId) > 0

/*	=============================================================================================================================================================
	STANDARD:													Execute Platform Proc - END
	=============================================================================================================================================================	*/