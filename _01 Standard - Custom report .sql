
/* 
	Created By		: Rihaaz   
	Date			: 2022-07 
	Function		: Displays the species common names for the selected species scientific record Supporting Documents : https://isometrixsoftware.atlassian.net/wiki/spaces/SQLKB/pages/11850179715/TCA4-1+Assessment  
	Report Name		: Species Common Names  
	Modification History: 
---------------------------------------------------------------------------------------------------------------------------------------------------------- 
Modify Date    App Version    Modified By    Change Code    Reason for modification    
Summary 
----------------------------------------------------------------------------------------------------------------------------------------------------------  
-- ========================================================================================================================================================== */
set
    nocount on;

if (1 = 2) begin
set
    fmtonly off;

end

/*  IMPORTANT NOTE ABOUT THIS TEMPLATE:   PERFORM A Ctrl + F AND LOOK FOR THE TEXT "MODIFY HERE". EACH SECTION THAT HAS THE "MODIFY HERE" TAG,  WILL REQUIRE ACTION FROM YOUR PART. THE SECTION WILL HAVE A CLEAR DESCRIPTION AROUND WHAT ACTION YOU  SHOULD TAKE. */
/*****************************************************************************************************/
/*****************************************************************************************************/
/********************************* VARIABLES AND TABLES CONFIG ***************************************/
/*****************************************************************************************************/
/*****************************************************************************************************/
/*****************************************************************************************************/
/************************************ SYSTEM REPORT VARIABLES ****************************************/
declare 
    @AuditOperationInsert uniqueidentifier = 'AF0A6A0E-1335-4E5C-A9E0-9321999FF9B8',
    @AuditOperationUpdate uniqueidentifier = 'BC4E64D9-8639-4F55-8552-E0BE95B4AF06',
    @AuditOperationDelete uniqueidentifier = 'C33C0A9A-2CC7-463D-9F42-A9DD100D4FDC',
    @UserTemplateIDFirstName uniqueidentifier = '38AB8B84-24FF-47F4-BB63-F7C20F413AD6',
    @UserTemplateIDLastName uniqueidentifier = 'A834E5ED-A31D-4D48-888C-DBB75830CDE6',
    @ControlTypeLabel uniqueidentifier = 'AA7546C3-9888-4273-8047-F10B7298CEEE',
    @ReportName nvarchar(1000),
    @ReportReference nvarchar(1000),
    @ReportExecutedByUserID uniqueidentifier,
    @ReportExecutedByUsername nvarchar(1000),
    @ReportExecutedByUserEmailAddress nvarchar(1000),
    @ReportExecutedByUserFullName nvarchar(1000),
    @ReportExecutedOnSiteName nvarchar(1000),
    @ReportExecutedOnSiteURL nvarchar(1000),
    @ReportCoverSubHeading nvarchar(1000),
    @ReportCoverFootnote nvarchar(1000),
    @SessionId uniqueidentifier,
    @SessionUserId uniqueidentifier,
    @ProxyUserId uniqueidentifier,
    @LanguageId uniqueidentifier,
    @RecordId uniqueidentifier,
    @ReportModuleId uniqueidentifier,
    @ReportInstanceId uniqueidentifier,
    @ReportInstanceHierarchy hierarchyid,
    @TranslationXml xml,
    @TranslationReturn bit = 0 --0 = Do Not Return Result Set | 1 = Return XML Result Set for Custom Report Setup    
    ,@RecordList      iso_custom.tt_RecordList   
    ,@PivotFieldList     iso_custom.tt_PivotFieldList   
    ,@SourceItemList     iso_custom.tt_SourceItemList   
    ,@TvpSourceItem      iso_core.tt_source_item_data   
    ,@ModuleId       uniqueidentifier;  
/*****************************************************************************************************/ /************************************ SYSTEM REPORT TABLES *******************************************/ 
drop table if exists 
    #ModuleFieldList, 
    #AllRecords, 
    #Translations, 
    #SourceItemTextReplace;  

create table 
    #ModuleFieldList 
        (   
            Id       int identity(1,1)   
            ,ModuleId     uniqueidentifier not null   
            ,ModuleDefinitionId   uniqueidentifier not null   
            ,ReportFieldName   nvarchar(500)  not null   
            ,ReportLabelLocId   nvarchar(500)     
            ,CoalesceMultiSelect  bit     not null   
            ,CoalesceMultiDelimeter  varchar(5)   null   
            ,DisplayFull    bit     not null   
            ,index idx__ModuleFieldList__cls clustered   (     ModuleId asc    ,ModuleDefinitionId asc     )    
            ,primary key nonclustered   (    Id asc   )   with (ignore_dup_key = off) 
        );  

create table
    #AllRecords 
        (   
            RecordId    uniqueidentifier   
            ,RecordNumber   int   
            ,InstanceId    uniqueidentifier   
            ,ModuleId    uniqueidentifier   
            ,Hierarchy    hierarchyid   
            ,AncRecordId   uniqueidentifier   
            ,AncInstanceId   uniqueidentifier   
            ,index idx__AllRecords__cls clustered   (    InstanceId asc    ,ModuleId asc    ,RecordId asc   ) 
        );  

create table 
    #Translations 
        (       
            Id       int identity(1,1)   
            ,Locale      nvarchar(500)   
            collate DATABASE_DEFAULT not null   
            ,LocId      nvarchar(500)   collate DATABASE_DEFAULT not null   
            ,Translation    nvarchar(4000)   collate DATABASE_DEFAULT     
            ,primary key nonclustered   (    Id asc   )   with (ignore_dup_key = off) 
        );  
create table 
    #SourceItemTextReplace 
        (    
            id                             uniqueidentifier    
            ,sq                             int identity(1,1)   
            ,sourceid                       uniqueidentifier    
            ,sourceitemid                   uniqueidentifier    
            ,anc_sourceitemid               uniqueidentifier    
            ,languageid                     uniqueidentifier    
            ,hierarchy                      hierarchyid         
            ,display                        nvarchar(max)  collate DATABASE_DEFAULT    
            ,display_full     nvarchar(max)  collate DATABASE_DEFAULT  
            ,factor                         nvarchar(max)  collate DATABASE_DEFAULT   
            ,url                            nvarchar(2000)   
            ,isactive                       bit             
            ,inactive_dueto_configchange    bit             
            ,datalabel                      nvarchar(max)  collate DATABASE_DEFAULT   
            ,display_full_id                nvarchar(max)  collate DATABASE_DEFAULT   
            ,value_databinding              nvarchar(max)  collate DATABASE_DEFAULT   
            ,rv                             rowversion    ,index idx__SourceItemTextReplace__sourceid_languageid_hierarchy nonclustered   (    sourceid asc    ,languageid    ,hierarchy   ) 
        );  
/*****************************************************************************************************/ /******************************************** MODULE ID'S ********************************************/ /*  MODIFY HERE:    IN THIS SECTION, YOU SHOULD DECLARE ALL OF YOUR VARIABLES THAT YOU WILL BE USING IN YOUR CUSTOM   SCRIPTS BELOW. YOU SHOULD DECLARE ALL THE MODULE ID'S AND THEN INSERT INTO THE #ModuleFieldList  TABLE THE FIELDS YOU WANT TO BRING THROUGH FOR THE REPORT */  --Other Modules (Do not inlcude the report moduleid Ancestors or Children)
 --declare @ModuleId_[ModuleName]   uniqueidentifier = '' ;  
 /*****************************************************************************************************/ 
 /******************************************* MODULE FIELDS *******************************************/
  /*  MODIFY HERE:   IN THIS SECTION IT IS IMPORTANT TO TAKE NOT OF THE FILEDS THAT YOU WILL NEED TO INSERT FOR  YOUR DATASET.   ModuleId      = MODULEID OF WHICH THE FIELDS BELONG TO  ModuleDefinitionId    = MODULEDEFINITIONID OF THE FIELD YOU WANT TO DISPLAY IN THE REPORT  ReportFieldName     = NAME OF COLUMN FOR DATASET  ReportLabelLocId    = USED FOR MULTI LANGUAGE - THIS WILL BE USED TO DEFINE A FIELD ON           THE REPORT RDLC TO TRANSLATE LABELS AND OTHER NON DATA TEXT           THE "VALUELOCID" PROPERTY ON THE RDLC NEEDS TO MATCH THIS FIELD  CoalesceMultiSelect    = RELATES TO ANY MULTI-SELECT FIELD            1 - COALESCE ALL VALUES INTO ONE ROW, DELIMITERED BY HE              CoalesceMultiDelimeter FIELD            0 - RETURNS A SEPERATE TABLE FOR EACH MULTI SELECT FIELD  DisplayFull      = FOR ANY MULTI-TIERED SOURCES            1 - USE THE DISPLAY FULL VALUE            0 - USE THE NORMAL DISPLAY VALUE */  
Declare   
    @InstanceId_SpeciesReference            uniqueidentifier = N'25AB9EC4-2366-41F9-BF8A-98486BD06149'	  
    ,@InstanceId_SpeciesCommonName          uniqueidentifier = N'69FB39B7-D5B8-41FE-BFCD-CA86C2CF6F06'    
    ,@ModuleId_SpeciesReference             uniqueidentifier = N'82D2DF26-47FA-4C5C-8543-5B2D70391231'  
    ,@ModuleId_SpeciesCommonName            uniqueidentifier = N'6DEC280A-D081-45C1-A5A9-40FAEDE592AD'    
    ,@ModDefId_sref_SpeciesScientificName   uniqueidentifier = N'CED45369-35C9-4765-9FF6-1204951627B4'  
    ,@ModDefId_sc_SpeciesCommonName         uniqueidentifier = N'30377F52-1D5D-48C9-871D-B0878DAE2BC0'  
    ,@ModDefId_sc_Language                  uniqueidentifier = N'3CE08DFD-2366-4071-A0C0-E861AFC32118' 
     
insert into 
    #ModuleFieldList 
    (  
        ModuleId  
        ,ModuleDefinitionId     
        ,ReportFieldName  
        ,ReportLabelLocId  
        ,CoalesceMultiSelect  
        ,CoalesceMultiDelimeter  
        ,DisplayFull ) 
values 
    (
        @ModuleId_SpeciesReference   
        ,@ModDefId_sref_SpeciesScientificName   
        ,'sr_SpeciesScientificName'   
        ,'sr_SpeciesScientificName'  
        ,0   
        ,null   
        ,1  
    ),  
    (    
        @ModuleId_SpeciesCommonName   
        ,@ModDefId_sc_SpeciesCommonName  
        ,'sc_SpeciesCommonName'   
        ,'sc_SpeciesCommonName'   
        ,0   
        ,null   
        ,1  
    ),  
    (   
        @ModuleId_SpeciesCommonName   
        ,@ModDefId_sc_Language   
        ,'sc_Language'   
        ,'sc_Language'   
        ,0   
        ,null   
        ,1
     ) 
-- (@ModuleId_[ModuleName], [ModuleDefinitionId], [ReportFieldName], [ReportLabelLocId] --  ,[CoalesceMultiSelect], [CoalesceMultiDelimeter], [DisplayFull]) 
--select * from #ModuleFieldList
--return  

update statistics #ModuleFieldList; 

/*****************************************************************************************************/ 
/********************************************* END CONFIG ********************************************/
/*****************************************************************************************************/   
/*****************************************************************************************************/ 
/*****************************************************************************************************/ 
/******************************************* DEBUG SCRIPT ********************************************/ 
/*****************************************************************************************************/ 
/*****************************************************************************************************/
/*  MODIFY HERE:    IN THE BELOW DEBUG SCRIPT TO YOUR MODULE ID AND INSTANCE ID VARIABLES WHICH YOU DECLARED IN THE   Module / Field / Varialble Config SECTION AT THE BEGINNING OF THE SCRIPT. THE VARIABLES SHOULD BE  THE MODULE AND INSTANCE FROM WHERE YOU ARE RETRIEVING YOUR REPORT DATA.  
--*/ 
-- Comment this line out for debug purposes 
/*
declare 
    @ReportRecordNumber                     int                     = 1  
	,@InstanceId                             uniqueidentifier       = N'25AB9EC4-2366-41F9-BF8A-98486BD06149' -- SpeciesReference  
    ,@RecordIdReport                        uniqueidentifier   
    ,@ReportId                              uniqueidentifier        = N'37DCAFF8-EC18-4605-8269-48F605F88380' -- Species Common Names   
    ,@xml                                   xml;  
            
select 
    @TranslationReturn                                              = 1  
    ,@RecordIdReport                                                = (select id from iso_trans.t_module where instanceid = @InstanceId             and recordnumber = @ReportRecordNumber)   
    ,@xml                                                           = N'<iso sessionuserid="A0F23DB3-E96A-4E31-9C0A-B411663FCCA0" sessionid="CA001ED8-C609-4235-A8BE-3FBD4B653FF5" proxyuserid="" languageid="A50A7F35-56F8-451E-82D9-946BD9ADEDB4">            <item recordid="'+convert(nvarchar(max), @RecordIdReport)+'" reportid="19ADE9EB-B3ED-4710-BDC0-0BFDA6563750" /></iso>';  

 --*/ -- Comment this line out for debug purposes 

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

select  
    @SessionUserId                                                  =  (select f.value from iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionuserid', N'nvarchar(max)')) f)   
    ,@SessionId                                                     =  (select f.value from iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionid', N'nvarchar(max)')) f)   
    ,@ProxyUserId                                                   =  (select f.value from iso_core.fn_inline_xpath_uuid(x.d.value(N'@proxyuserid', N'nvarchar(max)')) f)   
    ,@LanguageId                                                    =  (select f.value from iso_core.fn_inline_xpath_uuid(x.d.value(N'@languageid', N'nvarchar(max)')) f) 
from 
    @xml.nodes( N'//iso' ) x(d);   

select  
    @RecordId                                                       =  (select f.value from iso_core.fn_inline_xpath_uuid(x.d.value(N'@recordid', N'nvarchar(max)')) f) 
from 
    @xml.nodes( N'//iso/item' ) x(d);  --Report Module Info (Where the report generates from) 

select  
    @ReportInstanceId                                               =  instanceid   
    ,@ReportModuleId                                                =  moduleid 
from 
    iso_trans.t_module 
where 
    id                                                              =  @RecordId;  
    
select 
    @ReportInstanceHierarchy =  hierarchy 
from 
    iso_core.t_module_instance 
where 
    id                                                              =  @ReportInstanceId 
and  
    moduleid                                                        =  @ReportModuleId; 

/*****************************************************************************************************/ 
/************************************* INSTANCE TREE RECORD TABLE ************************************/ 
/*  IMPORTANT:   THIS PROCEDURE TAKES THE RECORDID AND THE INSTANCEid AND BUILDS A TABLE WHICH CONTAINS THE  RECORDS OF ITSELF, THE PARENT AND THE SUB MODULES WITHIN ITS NODE STRUCTURE    THIS WILL BE USED IN IN THE SOURCEITEM CALL AS WELL AS USED FOR GETTING THE RECORDS FOR EACH  DATASET */  

exec 
    iso_custom.RecordHierarchyGet    
        @SessionUserId                                              =  @SessionUserId   
        ,@SessionId                                                 =  @SessionId   
        ,@ProxyUserId                                               =  @ProxyUserId   
        ,@LanguageId                                                =  @LanguageId
        ,@RecordId                                                  =  @RecordId   
        ,@InstanceId                                                =  @ReportInstanceId;  

/*****************************************************************************************************/ 
/**************************************** SOURCE ITEM TABLE ******************************************/ 
insert into 
    @TvpSourceItem 
        (   
            sourceid   
            ,sourceitemid 
        ) 
select distinct   
    isnull(ctmd.sourceid, tmi.checklistsourceid)   
    ,tmd.value_uniqueidentifier                                     as  sourceitemid 
from 
    #AllRecords                                             apc 
inner join   
    iso_core.t_module_instance                              tmi     on      tmi.id         =  apc.InstanceId  
inner join   
    iso_trans.t_module_data                                 tmd     on      tmd.recordid   =  apc.RecordId 
inner join   
    iso_core.t_module_definition                            ctmd    on      ctmd.id        =  tmd.moduledefinitionid and  
        (   
            ctmd.sourceid        is not null   or ctmd.controltypeid     =  'C896B544-1F81-4B3F-AD89-3FFD4217983B'   
        ) 
inner join   
    #ModuleFieldList                                        mfl     on      mfl.ModuleId   =  ctmd.moduleid and  mfl.ModuleDefinitionId     =  ctmd.id 
;           

exec 
    iso_core.LoadSourceItemText    
        @SessionUserId      =  @SessionId    
        ,@SessionId         =  @SessionUserId        
        ,@ProxyUserId       =  @ProxyUserId      
        ,@LanguageId        =  @LanguageId       
        ,@TvpSourceItem     =  @TvpSourceItem;  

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
select 
    sourceid   
    ,sourceitemid   
    ,anc_sourceitemid   
    ,languageid   
    ,hierarchy   
    ,display   
    ,display_full   
    ,factor   
    ,isactive 
from 
    #SourceItemTextReplace;  

drop table #SourceItemTextReplace;  

/*****************************************************************************************************/ 
/***************************************** REPORT VARIABLES ******************************************/ 

set  @ReportCoverSubHeading                                             =  '' /*MODIFIY HERE - For Report Templates with Cover Pages this will appear on the First Page*/ 
set  @ReportCoverFootnote                                               =  '' /*MODIFIY HERE - For Report Templates with Cover Pages this will appear on the First Page*/  

select 
    @ReportName                                                         =  isnull([name], 'Species Common Names') 
from  
    iso_core.t_report_translation  
where 
    reportid            =  @ReportId  
and  
    languageid          =  @LanguageId
;  

select 
    @ReportReference                                                    =  concat(substring(tmi.hierarchy.ToString(), 2, len(tmi.hierarchy.ToString())-2), '-', tm.recordnumber) 
from 
    iso_trans.t_module                                      tm 
inner join   
    iso_core.t_module_instance                              tmi         on      tmi.id  =  tm.instanceid and  tmi.moduleid      =  tm.moduleid
where 
    tm.id               =  @RecordId
;  

select  
    @ReportExecutedOnSiteName                                           =  s.[value] 
from 
    iso_core.fn_inline_setting_by_term(N'site_name', null ) s
;  

select top(1)    
    @ReportExecutedOnSiteURL                                            =  replace(tl.url, N'/default.aspx', '') 
from  
    iso_core.t_login                                         tl  
inner join   
    iso_core.t_user                                          tu         on      tu.id   =  tl.userid  
where  
    tl.userid       =  @SessionUserId 
order by    
    tl.dt desc
;  

select 
    @ReportExecutedByUserID                                             =  u.id   
    ,@ReportExecutedByUsername                                          =  u.username   
    ,@ReportExecutedByUserEmailAddress                                  =  u.email   
    ,@ReportExecutedByUserFullName                                      =  ud1.value_nvarchar + ' ' + ud2.value_nvarchar 
from 
    iso_core.t_user                                         u           
inner join   
    iso_core.t_user_definition                              ud1         on      ud1.userid      =  u.id     and  ud1.usertemplateid     =  @UserTemplateIDFirstName 
inner join   
    iso_core.t_user_definition                              ud2         on      ud2.userid      =  u.id     and  ud2.usertemplateid     =  @UserTemplateIDLastName 
where 
    u.id        =  @SessionUserId;  
/*****************************************************************************************************/ 
/************************** REPORT INFORMATION (FIRST, DEFAULT RESULT SET) ***************************/ 
/*
select 
    @ReportName                                                         as  'ReportName'   
    ,@LanguageId                                                        as  'ReportLanguageId'   
    ,convert(nvarchar(max), @xml)                                       as  'ReportXML'   
    ,@ReportExecutedByUserID                                            as  'ReportExecutedByUserID'   
    ,@ReportExecutedByUsername                                          as  'ReportExecutedByUsername'   
    ,@ReportExecutedByUserEmailAddress                                  as  'ReportExecutedByUserEmailAddress'   
    ,@ReportExecutedByUserFullName                                      as  'ReportExecutedByUserFullName'   
    ,@ReportExecutedOnSiteName                                          as  'ReportExecutedOnSiteName'   
    ,@ReportExecutedOnSiteURL                                           as  'ReportExecutedOnSiteURL'   
    ,@ReportReference                                                   as  'ReportReference'   
    ,@ReportCoverSubHeading                                             as  'ReportCoverSubHeading'   
    ,@ReportCoverFootnote                                               as  'ReportCoverFootnote'   
    
; 
--*/ 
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
/********************************************/ /**** START - [ModuleName] - START **********/ 

begin   

/* MODIFY HERE:     UPDATE THE @ModuleId_[moduleacronym] WITH ONE OF THE MODULEIDS     WHICH HAVE BEEN DECLARED   */   

    set  

        @ModuleId                                                           =  @ModuleId_SpeciesReference;    
    /*Instances*/   

    insert into     
        @RecordList   
            (      
                InstanceId     
                ,RecordId     
                ,AncInstanceId   
            )   
    select 
        InstanceId     
        ,RecordId     
        ,AncInstanceId   
    from 
        #AllRecords   
    where 
        ModuleId    =  @ModuleId
    ;    
        
    /*Fields that you want in the report*/   
    insert into 
        @PivotFieldList   
            (    
                ModuleDefinitionId    
                ,ReportFieldName    
                ,CoalesceMultiSelect    
                ,CoalesceMultiDelimeter    
                ,DisplayFull   
            )   
    select  
        ModuleDefinitionId     
        ,ReportFieldName     
        ,CoalesceMultiSelect     
        ,CoalesceMultiDelimeter     
        ,DisplayFull   
    from 
        #ModuleFieldList   
    where 
        ModuleId        = @ModuleId   
    order by 
        id;   

    /*Fields that you want in the report*/    

    --exec 
    --    iso_custom.RecordDataPivot      
    --        @SessionUserId          = @SessionUserId      
    --        ,@SessionId             = @SessionId      
    --        ,@ProxyUserId           = @ProxyUserId      
    --        ,@LanguageId            = @LanguageId      
    --        ,@ModuleId              = @ModuleId      
    --        ,@RecordList            = @RecordList      
    --        ,@PivotFieldList        = @PivotFieldList      
    --        ,@SourceItemList        = @SourceItemList
    --;    

end 
--*/
/**** END - [ModuleName] - END **************/ 

/******************** COPY THIS FOR EACH MODULE / INSTANCE YOU WANT TO GET DATA FOR ******************/  
/********************************************/ 
/**** START - [ModuleName] - START **********/  
exec 
    iso_bespoke.ds_SpeciesName
        @recordid  
/**** END - [ModuleName] - END **************/  

/**************************************** END CUSTOM QUERIES *****************************************/
/*****************************************************************************************************/   
/*****************************************************************************************************/ 
/*****************************************************************************************************/ 
/******************************* DATASETS - LAST RESULT SET FOR REPORTS ******************************/ 
/*****************************************************************************************************/ 
/*****************************************************************************************************/  
/************************************* SYSTEM DATASET - ALWAYS FIRST *********************************/ 

--select '0' as 'RecordSet', 'ds_ReportInformation' as 'RecordSetName' 
--union all 
select '1' as 'RecordSet', 'ds_SpeciesName' as 'RecordSetName'  
--*/ 
/*****************************************************************************************************/ 
/****************************************** END DATA SETS ********************************************/ 
/*****************************************************************************************************/   
/*****************************************************************************************************/ 
/*****************************************************************************************************/ 
/************************************* DATASET - TRANSLATIONS ****************************************/
/*****************************************************************************************************/ 
/*****************************************************************************************************/ 
/*
if 
    @TranslationReturn = 1 
begin   
    insert into 
        #Translations  
            (    
                Locale    
                ,LocId    
                ,Translation    
            )  
    select 
        tl.Locale    
        ,mf.ReportLabelLocId    
        ,tmdt.[label]  
    from 
        iso_core.t_language                                             tl  
    inner join    
        iso_core.t_module_definition_translation                        tmdt        on  tmdt.languageid      =  tl.id  
    inner join    
        #ModuleFieldList                                                mf          on  mf.ModuleDefinitionId      =  tmdt.moduledefinitionid  and  mf.ReportLabelLocId         is not null  
    where 
        tl.state_visible_id  = '7708B71B-F0D7-4ABF-99B9-81EAFC9286FE';    

    /*   MODIFY:    UPDATE ANY TRANSLATIONS THAT YOU DO NOT WANT TO USE FROM THE FIELD NAMES      Copy the below update as much as required  */  

    --update #Translations  
    --set  Translation    =  '' 
    --New Translation  
    --where Locale     =  '' --en-ZA / es-US  
    --and  LocId     =  ''  
    --;  
    
    /*   MODIFY:    INSERT INTO THE TRANSLATIONS TABLE ANY LABELS WHICH ARE CUSTOM AND NOT THE NORMAL    THE LOCID's USED IN  THE EMPLATE HAVE BEEN PREPOPULATED.      USE THIS TO GET LOCALE INFO:    select * from iso_core.t_language   */  
    insert into #Translations  
        (    
            Locale    
            ,LocId    
            ,Translation    
        )  
    values     
        --English     
        ('en-ZA', 'REPORT_GLOBAL_PAGE','Page ')
        ,('en-ZA', 'REPORT_GLOBAL_PAGEOF', ' of ')
        ,('en-ZA', 'REPORT_REFNO','Ref No: ')
        ,('en-ZA', 'REPORT_GENERATEDBY', 'Report generated by ')    
        ,('en-ZA', 'REPORT_ON', ' on ')    
        ,('en-ZA', 'REPORT_EXECUTIONDATE', 'Execution date: ')    
        ,('en-ZA', 'REPORT_SITEURL', 'Site URL: ')     
        --Spanish    
        ,('es-US', 'REPORT_GLOBAL_PAGE', 'Página ')    
        ,('es-US', 'REPORT_GLOBAL_PAGEOF', ' de ')    
        ,('es-US', 'REPORT_REFNO', 'Número de referencia: ')   
        ,('es-US', 'REPORT_GENERATEDBY', 'Informe generado por ')    
        ,('es-US', 'REPORT_ON', ' en ')   
        ,('es-US', 'REPORT_EXECUTIONDATE', 'Fecha de ejecución: ')    
        ,('es-US', 'REPORT_SITEURL', 'Sitio URL: ')    
        --,('[LOCALE]', '[LOCID]', '[TRANSLATION]')  
    ;   
    select  
        @TranslationXml                     =  (             select tl.Locale      as '@Locale'               ,(                select tt.LocId   as '@LocId'                  ,tt.Translation "*"                from #Translations  tt                where tt.Locale   =  tl.Locale                for xml path('Fields'), type               )             from #Translations  tl             group by               tl.Locale             for xml path('Locales'), root('Translations')            );   
    select 
        @TranslationXml   as  XmlTranslation;  
end
--*/