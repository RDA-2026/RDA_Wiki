/*
Created By				: Soretha Hill

Date					: 14 April 2021
Function				: Inspection Report
Supporting Documents	: [Sharepoint link to documentation/FDS]

Report Name				: Inspection Report
----------------------------------------------------------------------------------------------------------------------------------------------------------
Modify Date				Change Code				Modified By				Reason for modification
----------------------------------------------------------------------------------------------------------------------------------------------------------


----------------------------------------------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------------------------------------------
*/

set nocount on;

if (1=2)
begin
		set fmtonly off;
end

/*
	IMPORTANT NOTE ABOUT THIS TEMPLATE:

	PERFORM A Ctrl + F AND LOOK FOR THE TEXT "MODIFY HERE". EACH SECTION THAT HAS THE "MODIFY HERE" TAG,
	WILL REQUIRE ACTION FROM YOUR PART. THE SECTION WILL HAVE A CLEAR DESCRIPTION AROUND WHAT ACTION YOU
	SHOULD TAKE.
*/

/*****************************************************************************************************/
/*****************************************************************************************************/
/********************************* VARIABLES AND TABLES CONFIG ***************************************/
/*****************************************************************************************************/
/*****************************************************************************************************/

/*****************************************************************************************************/
/************************************ SYSTEM REPORT VARIABLES ****************************************/
declare	@AuditOperationInsert				uniqueidentifier	= N'AF0A6A0E-1335-4E5C-A9E0-9321999FF9B8'
		,@AuditOperationUpdate				uniqueidentifier	= N'BC4E64D9-8639-4F55-8552-E0BE95B4AF06'
		,@AuditOperationDelete				uniqueidentifier	= N'C33C0A9A-2CC7-463D-9F42-A9DD100D4FDC'
		
		,@UserTemplateIDFirstName			uniqueidentifier	= N'38AB8B84-24FF-47F4-BB63-F7C20F413AD6'
		,@UserTemplateIDLastName			uniqueidentifier	= N'A834E5ED-A31D-4D48-888C-DBB75830CDE6'

		,@ControlTypeLabel					uniqueidentifier	= N'AA7546C3-9888-4273-8047-F10B7298CEEE'

		,@ReportName						nvarchar(1000)
		,@ReportReference					nvarchar(1000)
		,@ReportExecutedByUserID			uniqueidentifier
		,@ReportExecutedByUsername			nvarchar(1000)
		,@ReportExecutedByUserEmailAddress	nvarchar(1000)
		,@ReportExecutedByUserFullName		nvarchar(1000)
		,@ReportExecutedOnSiteName			nvarchar(1000)
		,@ReportExecutedOnSiteURL			nvarchar(1000)
		,@ReportCoverSubHeading				nvarchar(1000)
		,@ReportCoverFootnote				nvarchar(1000)
				
		,@SessionId							uniqueidentifier
		,@SessionUserId						uniqueidentifier
		,@ProxyUserId						uniqueidentifier
		,@LanguageId						uniqueidentifier
		,@RecordId							uniqueidentifier

		,@ReportModuleId					uniqueidentifier
		,@ReportInstanceId					uniqueidentifier
		,@ReportInstanceHierarchy			hierarchyid

		,@TranslationXml					xml
		,@TranslationReturn					bit					=	1	--0 = Do Not Return Result Set | 1 = Return XML Result Set for Custom Report Setup

		,@RecordList						iso_custom.tt_RecordList
		,@PivotFieldList					iso_custom.tt_PivotFieldList
		,@SourceItemList					iso_custom.tt_SourceItemList
		,@TvpSourceItem						iso_core.tt_source_item_data
		,@ModuleId							uniqueidentifier;

/*****************************************************************************************************/
/************************************ SYSTEM REPORT TABLES *******************************************/
drop table if exists #ModuleFieldList, #AllRecords, #Translations, #SourceItemTextReplace;

create table #ModuleFieldList
(
		Id							int	identity(1,1)
		,ModuleId					uniqueidentifier	not null
		,ModuleDefinitionId			uniqueidentifier	not null
		,ReportFieldName			nvarchar(500)		not null
		,ReportLabelLocId			nvarchar(500)		
		,CoalesceMultiSelect		bit					not null
		,CoalesceMultiDelimeter		varchar(5)			null
		,DisplayFull				bit					not null
		,index idx__ModuleFieldList__cls clustered
		(
			 ModuleId asc
			,ModuleDefinitionId asc		
		) 
		,primary key nonclustered
		(
			Id asc
		)
		with (ignore_dup_key = off)
);

create table #AllRecords
(
		RecordId				uniqueidentifier
		,RecordNumber			int
		,InstanceId				uniqueidentifier
		,ModuleId				uniqueidentifier
		,Hierarchy				hierarchyid
		,AncRecordId			uniqueidentifier
		,AncInstanceId			uniqueidentifier
		,index idx__AllRecords__cls clustered
		(
			InstanceId asc
			,ModuleId asc
			,RecordId asc
		)
);

create table #Translations
(
		Id							int	identity(1,1)
		,Locale						nvarchar(500)			collate DATABASE_DEFAULT	not null
		,LocId						nvarchar(500)			collate DATABASE_DEFAULT	not null
		,Translation				nvarchar(4000)			collate DATABASE_DEFAULT		
		,primary key nonclustered
		(
			Id asc
		)
		with (ignore_dup_key = off)
);

create table #SourceItemTextReplace
(
		 id                             uniqueidentifier 
		,sq                             int identity(1,1)
		,sourceid                       uniqueidentifier 
		,sourceitemid                   uniqueidentifier 
		,anc_sourceitemid               uniqueidentifier 
		,languageid                     uniqueidentifier 
		,hierarchy                      hierarchyid      
		,display                        nvarchar(max)		collate DATABASE_DEFAULT 
		,display_full					nvarchar(max)		collate DATABASE_DEFAULT
		,factor                         nvarchar(max)		collate DATABASE_DEFAULT
		,url                            nvarchar(2000)
		,isactive                       bit          
		,inactive_dueto_configchange    bit          
		,datalabel                      nvarchar(max)		collate DATABASE_DEFAULT
		,display_full_id                nvarchar(max)		collate DATABASE_DEFAULT
		,value_databinding              nvarchar(max)		collate DATABASE_DEFAULT
		,rv                             rowversion 
		,index idx__SourceItemTextReplace__sourceid_languageid_hierarchy nonclustered
		(
			sourceid asc
			,languageid
			,hierarchy
		)
);

/*****************************************************************************************************/
/******************************************** MODULE ID'S ********************************************/
/*
	MODIFY HERE:
	
	IN THIS SECTION, YOU SHOULD DECLARE ALL OF YOUR VARIABLES THAT YOU WILL BE USING IN YOUR CUSTOM 
	SCRIPTS BELOW. YOU SHOULD DECLARE ALL THE MODULE ID'S AND THEN INSERT INTO THE #ModuleFieldList
	TABLE THE FIELDS YOU WANT TO BRING THROUGH FOR THE REPORT
*/

--Other Modules (Do not inlcude the report moduleid Ancestors or Children)
declare	 @ModuleID_i				uniqueidentifier	=	N'B7BE88A8-303B-4376-8493-FADD6D2F8DB0'	--Inspections
		,@ModuleID_f				uniqueidentifier	=	N'92E56296-C110-4E25-9845-4252744B5786'	--Findings
		,@ModuleID_a				uniqueidentifier	=	N'EAA35FA1-8389-4D78-B97B-797D8BB9DAD0'	--Actions

;

/*****************************************************************************************************/
/******************************************* MODULE FIELDS *******************************************/
/*
	MODIFY HERE:

	IN THIS SECTION IT IS IMPORTANT TO TAKE NOT OF THE FILEDS THAT YOU WILL NEED TO INSERT FOR
	YOUR DATASET.

	ModuleId						=	MODULEID OF WHICH THE FIELDS BELONG TO
	ModuleDefinitionId				=	MODULEDEFINITIONID OF THE FIELD YOU WANT TO DISPLAY IN THE REPORT
	ReportFieldName					=	NAME OF COLUMN FOR DATASET
	ReportLabelLocId				=	USED FOR MULTI LANGUAGE - THIS WILL BE USED TO DEFINE A FIELD ON
										THE REPORT RDLC TO TRANSLATE LABELS AND OTHER NON DATA TEXT
										THE "VALUELOCID" PROPERTY ON THE RDLC NEEDS TO MATCH THIS FIELD
	CoalesceMultiSelect				=	RELATES TO ANY MULTI-SELECT FIELD
											1 - COALESCE ALL VALUES INTO ONE ROW, DELIMITERED BY HE 
												CoalesceMultiDelimeter FIELD
											0 - RETURNS A SEPERATE TABLE FOR EACH MULTI SELECT FIELD
	DisplayFull						=	FOR ANY MULTI-TIERED SOURCES
											1 - USE THE DISPLAY FULL VALUE
											0 - USE THE NORMAL DISPLAY VALUE
*/

insert into #ModuleFieldList
(
	ModuleId
	,ModuleDefinitionId			
	,ReportFieldName
	,ReportLabelLocId
	,CoalesceMultiSelect
	,CoalesceMultiDelimeter
	,DisplayFull
)
values
	/*Inspections*/
	  (@ModuleID_i, N'1245AEF0-33C6-4C52-8EBE-9EBC5B91BF81', 'BusinessUnit', 'FIELD_BUSINESSUNIT', 0, '', 1)
	 ,(@ModuleID_i, N'34C99D1C-9A7D-4BDB-81C7-109EEC9B5926', 'Riskdiscipline', 'FIELD_RISKDISCIPLINE', 1, ' | ', 1)
	 ,(@ModuleID_i, N'77D51D6F-A09A-4CC0-ADEB-8536320AA0BB', 'InspectionType', 'FIELD_INSPECTIONTYPE', 0, '', 0)				--Data Not returning
	 ,(@ModuleID_i, N'5D0FDFD9-8448-44C2-98C3-9C4DD80F78EB', 'InspectionDate', 'FIELD_INSPECTIONDATE', 0, '', 0)
	 ,(@ModuleID_i, N'C8DF9FED-133A-4AFD-BD25-C1BA9A9C16CF', 'InspectionTime', 'FIELD_INSPECTIONTIME', 0, '', 0)
	 ,(@ModuleID_i, N'1B7F9E95-D550-4113-9B52-580290EBFD0F', 'InspectionConductedBy', 'FIELD_INPECTIONCONDUCTEDBY', 0, '', 1)
	 ,(@ModuleID_i, N'58E56654-402C-45DE-8794-3A814AB320A4', 'InspectionTeam', 'FIELD_INSPECTIONTEAM', 0, '', 0)

	 /*Findings*/
	 ,(@ModuleID_f, N'40ECC722-B08B-48F3-9906-3CFCE527C5CD', 'FindingDescription', '', 0, '', 0)
	 ,(@ModuleID_f, N'434D9128-5EBC-4E25-9836-72A2C4451733', 'FindingOwner', '', 0, '', 1)
	 ,(@ModuleID_f, N'7689E71C-DC7E-41C1-9124-C6312596E956', 'FindingClassification', '', 0, '', 1)
	 ,(@ModuleID_f, N'763B9B77-A105-47D2-8AED-10F4D0E482DE', 'FindingStatus', '', 0, '', 1)

	 /*Actions*/
	 ,(@ModuleID_a, N'1255F613-A69C-476A-8B05-4B87E5CA009F', 'ActionDescription', '', 0, '', 0)
	 ,(@ModuleID_a, N'7854D003-23E6-4A2E-AF2E-357C965FA684', 'Responsibleperson', 'FIELD_RESPONSIBLEPERSON', 0, '', 1)
	 ,(@ModuleID_a, N'A1A7A250-4916-472D-A6A5-CDA980F5DA52', 'ActionDueDate', '', 0, '', 0)
	 ,(@ModuleID_a, N'FEEDA1FF-BDED-41F2-A970-81E75BE28850', 'ActionStatus', '', 0, '', 1)



update statistics #ModuleFieldList;
/*****************************************************************************************************/
/********************************************* END CONFIG ********************************************/
/*****************************************************************************************************/


/*****************************************************************************************************/
/*****************************************************************************************************/
/******************************************* DEBUG SCRIPT ********************************************/
/*****************************************************************************************************/
/*****************************************************************************************************/
/*
	MODIFY HERE:
	
	IN THE BELOW DEBUG SCRIPT TO YOUR MODULE ID AND INSTANCE ID VARIABLES WHICH YOU DECLARED IN THE 
	Module / Field / Varialble Config SECTION AT THE BEGINNING OF THE SCRIPT. THE VARIABLES SHOULD BE
	THE MODULE AND INSTANCE FROM WHERE YOU ARE RETRIEVING YOUR REPORT DATA.

*/
/*
--
declare @ReportRecordNumber			int					=	1
		,@InstanceId				uniqueidentifier	=	'D9A8DB93-E3EF-4C40-B3B9-5FE8F6D5AFE2'
		,@RecordIdReport			uniqueidentifier
		,@ReportId					uniqueidentifier
		,@xml						xml;

select
	@TranslationReturn				=	1
	,@RecordIdReport				=	(select id from iso_trans.t_module where instanceid = @InstanceId 
											and recordnumber = @ReportRecordNumber)

	,@xml							=	N'<iso sessionuserid="A0F23DB3-E96A-4E31-9C0A-B411663FCCA0" sessionid="CA001ED8-C609-4235-A8BE-3FBD4B653FF5" proxyuserid="" languageid="A50A7F35-56F8-451E-82D9-946BD9ADEDB4">
											<item recordid="'+convert(nvarchar(max), @RecordIdReport)+'" reportid="19ADE9EB-B3ED-4710-BDC0-0BFDA6563750" /></iso>';


*/ -- Comment this line out for debug purposes

/*****************************************************************************************************/
/********************************************* END DEBUG *********************************************/
/*****************************************************************************************************/


/*****************************************************************************************************/
/*****************************************************************************************************/
/**************************************** INITILIZATION **********************************************/
/*****************************************************************************************************/
/*****************************************************************************************************/

/*****************************************************************************************************/
/************************************** SYSTEM REPORT VARIABLES **************************************/

select	 @SessionUserId				=		(select f.value from iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionuserid', N'nvarchar(max)')) f)
		,@SessionId					=		(select f.value from iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionid', N'nvarchar(max)')) f)
		,@ProxyUserId				=		(select f.value from iso_core.fn_inline_xpath_uuid(x.d.value(N'@proxyuserid', N'nvarchar(max)')) f)
		,@LanguageId				=		(select f.value from iso_core.fn_inline_xpath_uuid(x.d.value(N'@languageid', N'nvarchar(max)')) f)
from	@xml.nodes( N'//iso' ) x(d);


select	@RecordId					=		(select f.value from iso_core.fn_inline_xpath_uuid(x.d.value(N'@recordid', N'nvarchar(max)')) f)
from	@xml.nodes( N'//iso/item' ) x(d);

--Report Module Info (Where the report generates from)
select	 @ReportInstanceId			=		instanceid
		,@ReportModuleId			=		moduleid
from	iso_trans.t_module
where	id							=		@RecordId;

select	@ReportInstanceHierarchy	=		hierarchy
from	iso_core.t_module_instance
where	id							=		@ReportInstanceId
and		moduleid					=		@ReportModuleId;
/*****************************************************************************************************/
/************************************* INSTANCE TREE RECORD TABLE ************************************/
/*
	IMPORTANT:

	THIS PROCEDURE TAKES THE RECORDID AND THE INSTANCEid AND BUILDS A TABLE WHICH CONTAINS THE
	RECORDS OF ITSELF, THE PARENT AND THE SUB MODULES WITHIN ITS NODE STRUCTURE
	
	THIS WILL BE USED IN IN THE SOURCEITEM CALL AS WELL AS USED FOR GETTING THE RECORDS FOR EACH
	DATASET
*/

exec iso_custom.RecordHierarchyGet
		 @SessionUserId				=		@SessionUserId
		,@SessionId					=		@SessionId
		,@ProxyUserId				=		@ProxyUserId
		,@LanguageId				=		@LanguageId
		,@RecordId					=		@RecordId
		,@InstanceId				=		@ReportInstanceId;

/*
	INSERT HERE:
	
	THIS IS TO ADD DATA TO THE #AllRecords TABLE WHICH FALLS OUT OF THE RECORD HIERARCHY
	AN EXAMPLE WOULD BE GETTING DATA FROM AN ENTIRELY DIFFERENT PROCESS

*/

/* -- Comment this line out for inserting into the #AllRecords table
insert into #AllRecords
(
	RecordId
	,RecordNumber
	,InstanceId
	,ModuleId
	,Hierarchy
	,AncRecordId
	,AncInstanceId
)
select	it_tm.id
		,it_tm.recordnumber
		,it_tm.instanceid
		,it_tm.moduleid
		,ic_tmi.hierarchy
		,it_tma.anc_recordid
		,it_tma.anc_instanceid
from	iso_trans.t_module			it_tm
inner join
		iso_core.t_module_instance	ic_tmi
on		ic_tmi.id					=	it_tm.instanceid
left join
		iso_trans.t_module_ancestor	it_tma
on		it_tma.recordid				=		it_tm.id
and		it_tma.anc_instanceid		=		ic_tmi.ancid
where	it_tm.moduleid				=		@ModuleId_[moduleacronym]
and		it_tm.id					in		(
											--comma sepearted list or recordids /
											--select statement
											)

*/ -- Comment this line out for inserting into the #AllRecords table

/*****************************************************************************************************/
/**************************************** SOURCE ITEM TABLE ******************************************/
insert into @TvpSourceItem
(
		sourceid
		,sourceitemid
)
select	distinct
		isnull(ctmd.sourceid, tmi.checklistsourceid)
		,tmd.value_uniqueidentifier				as		sourceitemid
from	#AllRecords								apc
inner join
		iso_core.t_module_instance				tmi
on		tmi.id									=		apc.InstanceId
inner join
		iso_trans.t_module_data					tmd
on		tmd.recordid							=		apc.RecordId
inner join
		iso_core.t_module_definition			ctmd
on		ctmd.id									=		tmd.moduledefinitionid
and		(
			ctmd.sourceid								is not null
		or	ctmd.controltypeid					=		N'C896B544-1F81-4B3F-AD89-3FFD4217983B'
		)
inner join
		#ModuleFieldList						mfl
on		mfl.ModuleId							=		ctmd.moduleid
and		mfl.ModuleDefinitionId					=		ctmd.id
;
			   		 
exec	iso_core.LoadSourceItemText
			@SessionUserId						=		@SessionId
			,@SessionId							=		@SessionUserId    
			,@ProxyUserId						=		@ProxyUserId  
			,@LanguageId						=		@LanguageId   
			,@TvpSourceItem						=		@TvpSourceItem;

update statistics #SourceItemTextReplace;

insert into @SourceItemList
(
		 SourceId
		,SourceItemId
		,AncSourceItemId
		,LanguageId
		,Hierarchy
		,Display
		,DisplayFull
		,Factor
		,IsActive
)
select	sourceid
		,sourceitemid
		,anc_sourceitemid
		,languageid
		,hierarchy
		,display
		,display_full
		,factor
		,isactive
from	#SourceItemTextReplace;

drop table #SourceItemTextReplace;

/*****************************************************************************************************/
/***************************************** REPORT VARIABLES ******************************************/
set		@ReportCoverSubHeading				=		''	/*MODIFIY HERE - For Report Templates with Cover Pages this will appear on the First Page*/
set		@ReportCoverFootnote				=		''	/*MODIFIY HERE - For Report Templates with Cover Pages this will appear on the First Page*/

select	@ReportName							=		isnull([name], '[{!} Report not found]')
from 	iso_core.t_report_translation 
where	reportid							=		@ReportId 
and 	languageid							=		@LanguageId;

select	@ReportReference					=		concat(substring(tmi.hierarchy.ToString(), 2, len(tmi.hierarchy.ToString())-2), '-', tm.recordnumber)
from	iso_trans.t_module					tm
inner join
		iso_core.t_module_instance			tmi
on		tmi.id								=		tm.instanceid
and		tmi.moduleid						=		tm.moduleid
where	tm.id								=		@RecordId;

select 	@ReportExecutedOnSiteName			=		s.[value]
from	iso_core.fn_inline_setting_by_term(N'site_name', null ) s;

select top(1) 
		@ReportExecutedOnSiteURL			=		replace(tl.url, N'/default.aspx', '')
from 	iso_core.t_login					tl 
inner join
		iso_core.t_user						tu
on		tu.id								=		tl.userid 
where 	tl.userid							=		@SessionUserId
order by 
		tl.dt desc;

select	@ReportExecutedByUserID				=		u.id
		,@ReportExecutedByUsername			=		u.username
		,@ReportExecutedByUserEmailAddress	=		u.email
		,@ReportExecutedByUserFullName		=		ud1.value_nvarchar + ' ' + ud2.value_nvarchar
from	iso_core.t_user						u
inner join
		iso_core.t_user_definition			ud1 
on		ud1.userid							=		u.id 
and		ud1.usertemplateid					=		@UserTemplateIDFirstName
inner join
		iso_core.t_user_definition			ud2 
on		ud2.userid							=		u.id
and		ud2.usertemplateid					=		@UserTemplateIDLastName
where	u.id								=		@SessionUserId;

/*****************************************************************************************************/
/************************** REPORT INFORMATION (FIRST, DEFAULT RESULT SET) ***************************/
select	@ReportName							as		'ReportName'
		,@LanguageId						as		'ReportLanguageId'
		,convert(nvarchar(max), @xml)		as		'ReportXML'
		,@ReportExecutedByUserID			as		'ReportExecutedByUserID'
		,@ReportExecutedByUsername			as		'ReportExecutedByUsername'
		,@ReportExecutedByUserEmailAddress	as		'ReportExecutedByUserEmailAddress'
		,@ReportExecutedByUserFullName		as		'ReportExecutedByUserFullName'
		,@ReportExecutedOnSiteName			as		'ReportExecutedOnSiteName'
		,@ReportExecutedOnSiteURL			as		'ReportExecutedOnSiteURL'
		,@ReportReference					as		'ReportReference'
		,@ReportCoverSubHeading				as		'ReportCoverSubHeading'
		,@ReportCoverFootnote				as		'ReportCoverFootnote'
		;
/*****************************************************************************************************/
/***************************************** END INITILIZATION *****************************************/
/*****************************************************************************************************/


/*****************************************************************************************************/
/*****************************************************************************************************/
/************************* START CUSTOM QUERIES FOR REPORT RESULT SETS HERE **************************/
/*****************************************************************************************************/
/*****************************************************************************************************/

/*****************************************************************************************************/
/******************** COPY THIS FOR EACH MODULE / INSTANCE YOU WANT TO GET DATA FOR ******************/

/********************************************/
/**** START - Inspections - START **********/
begin

		set		@ModuleId		=		@ModuleId_i;

		/*Instances*/
		insert into @RecordList
		(
				 InstanceId
				,RecordId
				,AncInstanceId
		)
		select	InstanceId
				,RecordId
				,AncInstanceId
		from	#AllRecords
		where	ModuleId				=		@ModuleId;


		/*Fields that you want in the report*/
		insert into @PivotFieldList
		(
			ModuleDefinitionId			
			,ReportFieldName
			,CoalesceMultiSelect
			,CoalesceMultiDelimeter
			,DisplayFull
		)
		select	ModuleDefinitionId
				,ReportFieldName
				,CoalesceMultiSelect
				,CoalesceMultiDelimeter
				,DisplayFull
		from	#ModuleFieldList
		where	ModuleId				=	@ModuleId
		order by id;
		/*Fields that you want in the report*/

		exec	iso_custom.RecordDataPivot
					@SessionUserId		=	@SessionUserId
					,@SessionId			=	@SessionId
					,@ProxyUserId		=	@ProxyUserId
					,@LanguageId		=	@LanguageId
					,@ModuleId			=	@ModuleId
					,@RecordList		=	@RecordList
					,@PivotFieldList	=	@PivotFieldList
					,@SourceItemList	=	@SourceItemList;

		delete from @RecordList;
		delete from @PivotFieldList;

end
/**** END - Inspections - END **************/

/********************************************/
/**** START - Findings - START **********/
begin
		
		set		@ModuleId		=		@ModuleId_f;

		/*Instances*/
		insert into @RecordList
		(
				 InstanceId
				,RecordId
				,AncInstanceId
		)
		select	InstanceId
				,RecordId
				,AncInstanceId
		from	#AllRecords
		where	ModuleId				=		@ModuleId;

		/*Fields that you want in the report*/
		insert into @PivotFieldList
		(
			ModuleDefinitionId			
			,ReportFieldName
			,CoalesceMultiSelect
			,CoalesceMultiDelimeter
			,DisplayFull
		)
		select	ModuleDefinitionId
				,ReportFieldName
				,CoalesceMultiSelect
				,CoalesceMultiDelimeter
				,DisplayFull
		from	#ModuleFieldList
		where	ModuleId				=	@ModuleId
		order by id;
		/*Fields that you want in the report*/

		exec	iso_custom.RecordDataPivot
					@SessionUserId		=	@SessionUserId
					,@SessionId			=	@SessionId
					,@ProxyUserId		=	@ProxyUserId
					,@LanguageId		=	@LanguageId
					,@ModuleId			=	@ModuleId
					,@RecordList		=	@RecordList
					,@PivotFieldList	=	@PivotFieldList
					,@SourceItemList	=	@SourceItemList;

		delete from @RecordList;
		delete from @PivotFieldList;

end
/**** END - Findings - END **************/

/********************************************/
/**** START - Actions - START **********/
begin

		set		@ModuleId		=		@ModuleId_a;

		/*Instances*/
		insert into @RecordList
		(
				 InstanceId
				,RecordId
				,AncInstanceId
		)
		select	InstanceId
				,RecordId
				,AncInstanceId
		from	#AllRecords
		where	ModuleId				=		@ModuleId;

		/*Fields that you want in the report*/
		insert into @PivotFieldList
		(
			ModuleDefinitionId			
			,ReportFieldName
			,CoalesceMultiSelect
			,CoalesceMultiDelimeter
			,DisplayFull
		)
		select	ModuleDefinitionId
				,ReportFieldName
				,CoalesceMultiSelect
				,CoalesceMultiDelimeter
				,DisplayFull
		from	#ModuleFieldList
		where	ModuleId				=	@ModuleId
		order by id;
		/*Fields that you want in the report*/

		exec	iso_custom.RecordDataPivot
					@SessionUserId		=	@SessionUserId
					,@SessionId			=	@SessionId
					,@ProxyUserId		=	@ProxyUserId
					,@LanguageId		=	@LanguageId
					,@ModuleId			=	@ModuleId
					,@RecordList		=	@RecordList
					,@PivotFieldList	=	@PivotFieldList
					,@SourceItemList	=	@SourceItemList;

		delete from @RecordList;
		delete from @PivotFieldList;

end
/**** END - Actions - END **************/


/********************************************************************************************/
--Inspection Questions, Answer and Supporting Info
/********************************************************************************************/
exec iso_custom.ChecklistQuestionsGet
		@RecordId			=	@RecordId
		,@LanguageId		=	@LanguageId
		,@SessionId			=	@SessionId
		,@SessionUserId		=	@SessionUserId
		,@ProxyUserId		=	@ProxyUserId;



/********************************************************************************************/





/*****************************************************************************************************/
/**************************************** END CUSTOM QUERIES *****************************************/
/*****************************************************************************************************/


/*****************************************************************************************************/
/*****************************************************************************************************/
/******************************* DATASETS - LAST RESULT SET FOR REPORTS ******************************/
/*****************************************************************************************************/
/*****************************************************************************************************/

/************************************* SYSTEM DATASET - ALWAYS FIRST *********************************/
select	'0' as 'RecordSet', 'ds_ReportInformation' as 'RecordSetName'
union all


/************ NAME YOUR CUSTOM REPORT DATA SETS IN THE ORDER WHICH THEY ARE RETURNED *****************/
/*
	MODIFY HERE:
	
	EACH RESULT THAT YOUR QUERY IN THE "CUSTOM QUERY" SECTION RETURNS SHOULD BE RETURN.
	'RecordSet' NUMBERING SHOULD START AT "1" FOR CUSTOM QUERY RESULT SET SO THAT IT DOES NOT INTERFERE
	WITH THE DEFAULT SYSTEM DATASETS WHICH RETURNS THE REPORT INFORMATION AND LABEL TRANSLATIONS
*/

select	'1' as 'RecordSet', 'ds_Inspections'			as 'RecordSetName'
union all
select	'2' as 'RecordSet', 'ds_Findings'				as 'RecordSetName'
union all
select	'3' as 'RecordSet', 'ds_Actions'				as 'RecordSetName'
union all
select	'4' as 'RecordSet', 'ds_ChecklistQuestionsGet'	as 'RecordSetName'



/*****************************************************************************************************/
/****************************************** END DATA SETS ********************************************/
/*****************************************************************************************************/


/*****************************************************************************************************/
/*****************************************************************************************************/
/************************************* DATASET - TRANSLATIONS ****************************************/
/*****************************************************************************************************/
/*****************************************************************************************************/
if @TranslationReturn	=	1
begin

	insert into #Translations
	(
			Locale
			,LocId
			,Translation		
	)
	select	tl.Locale
			,mf.ReportLabelLocId
			,tmdt.[label]
	from	iso_core.t_language							tl
	inner join
			iso_core.t_module_definition_translation	tmdt
	on		tmdt.languageid								=		tl.id
	inner join
			#ModuleFieldList							mf
	on		mf.ModuleDefinitionId						=		tmdt.moduledefinitionid
	and		mf.ReportLabelLocId									is not null
	where	tl.state_visible_id		=	'7708B71B-F0D7-4ABF-99B9-81EAFC9286FE';


	/*
		MODIFY:

		UPDATE ANY TRANSLATIONS THAT YOU DO NOT WANT TO USE FROM THE FIELD NAMES 
	
		Copy the below update as much as required
	*/
	--update	#Translations
	--set		Translation				=		''	--New Translation
	--where	Locale					=		''	--en-ZA / es-US
	--and		LocId					=		''
	--;

	/*
		MODIFY:

		INSERT INTO THE TRANSLATIONS TABLE ANY LABELS WHICH ARE CUSTOM AND NOT THE NORMAL

		THE LOCID's USED IN  THE EMPLATE HAVE BEEN PREPOPULATED.
		
		USE THIS TO GET LOCALE INFO: 
		select * from iso_core.t_language

	*/
	insert into #Translations
	(
			Locale
			,LocId
			,Translation		
	)
	values
			 --English
			 ('en-ZA', 'REPORT_GLOBAL_PAGE', 'Page ')
			,('en-ZA', 'REPORT_GLOBAL_PAGEOF', ' of ')
			,('en-ZA', 'REPORT_REFNO', 'Ref No: ')
			,('en-ZA', 'REPORT_GENERATEDBY', 'Report generated by ')
			,('en-ZA', 'REPORT_ON', ' on ')
			,('en-ZA', 'REPORT_EXECUTIONDATE', 'Execution date: ')
			,('en-ZA', 'REPORT_SITEURL', 'Site URL: ')
			,('en-ZA', 'FIELD_INSPECTIONDETAIL', 'INSPECTION DETAIL')
			,('en-ZA', 'FIELD_INSPECTION', 'INSPECTION')
			,('en-ZA', 'FIELD_QUESTION', 'Question')
			,('en-ZA', 'FIELD_ANSWER', 'Answer')
			,('en-ZA', 'FIELD_SUPPORTINFINFORMATION', 'Supporting Information')
			,('en-ZA', 'FIELD_SECTION', 'Section')
			,('en-ZA', 'FIELD_GROUP', 'Group')
			,('en-ZA', 'FIELD_FINDINGS', 'Findings')
			,('en-ZA', 'FIELD_DESCRIPTION', 'Description')
			,('en-ZA', 'FIELD_OWNER', 'Owner')
			,('en-ZA', 'FIELD_CLASSIFICATION', 'Classification')
			,('en-ZA', 'FIELD_STATUS', 'Status')
			,('en-ZA', 'FIELD_ACTIONS', 'Actions')
			,('en-ZA', 'FIELD_DUEDATE', 'Due Date')
			
			
			
			--Spanish
			,('es-US', 'REPORT_GLOBAL_PAGE', 'Página ')
			,('es-US', 'REPORT_GLOBAL_PAGEOF', ' de ')
			,('es-US', 'REPORT_REFNO', 'Número de referencia: ')
			,('es-US', 'REPORT_GENERATEDBY', 'Informe generado por ')
			,('es-US', 'REPORT_ON', ' en ')
			,('es-US', 'REPORT_EXECUTIONDATE', 'Fecha de ejecución: ')
			,('es-US', 'REPORT_SITEURL', 'Sitio URL: ')
			,('es-US', 'FIELD_INSPECTIONDETAIL', 'DETALLE DE LA INSPECCIÓN')
			,('es-US', 'FIELD_INSPECTION', 'INSPECCIÓN')
			,('es-US', 'FIELD_QUESTION', 'Pregunta')
			,('es-US', 'FIELD_ANSWER', 'Respuesta')
			,('es-US', 'FIELD_SUPPORTINFINFORMATION', 'Información de Soporte')
			,('es-US', 'FIELD_SECTION', 'Sección')
			,('es-US', 'FIELD_GROUP', 'Grupo')
			,('es-US', 'FIELD_FINDINGS', 'Recomendaciones')
			,('es-US', 'FIELD_DESCRIPTION', 'Descripción')
			,('es-US', 'FIELD_OWNER', 'Dueña')
			,('es-US', 'FIELD_CLASSIFICATION', 'Clasificación')
			,('es-US', 'FIELD_STATUS', 'Estado')
			,('es-US', 'FIELD_ACTIONS', 'Comportamiento')
			,('es-US', 'FIELD_DUEDATE', 'Fecha de Vencimiento')
			

			--,('[LOCALE]', '[LOCID]', '[TRANSLATION]')
	;

	select	@TranslationXml		=		(
												select	tl.Locale						as	'@Locale'
														,(
															select	tt.LocId			as '@LocId'
																	,tt.Translation	"*"
															from	#Translations		tt
															where	tt.Locale			=		tl.Locale
															for xml path('Fields'), type
														)
												from	#Translations		tl
												group by
														tl.Locale
												for xml path('Locales'), root('Translations')
											);

	--select * from #Translations
	--select	'5' as 'RecordSet', 'ds_Translations'			as 'RecordSetName'	
	select @TranslationXml			as		XmlTranslation;

end