/*****************************************************************************************************/
        --This section has been inserted by the Software Engineering department in an attempt to replace 
        --the source item text view with a temporary table that contains a subset of source items used by the  
        --report. This is to prevent time-outs. 
        /*****************************************************************************************************/
        --get session details

        declare  @SessionUserId_f               uniqueidentifier        
                ,@SessionId_f                   uniqueidentifier
                ,@ProxyUserId_f                 uniqueidentifier
                ,@RecordId_f                    uniqueidentifier
                ,@instanceid_f                  uniqueidentifier
                ,@LanguageId_f                  uniqueidentifier;


        Select   @SessionUserId_f               = (select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionuserid', N'nvarchar(max)')) f)
	        ,@SessionId_f     	        = (select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@sessionid', N'nvarchar(max)')) f)    
	        ,@ProxyUserId_f                 = (select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@proxyuserid', N'nvarchar(max)')) f)
	        ,@LanguageId_f                  = (select f.value From iso_core.fn_inline_xpath_uuid(x.d.value(N'@languageid', N'nvarchar(max)')) f)
        From     
	        @xml.nodes(N'//iso') x(d);

        select	@RecordId_f                     = ( select f.value from iso_core.fn_inline_xpath_uuid( x.d.value( N'@recordid', N'nvarchar(max)' ) ) f )
        from	@xml.nodes( N'//iso/item' ) x(d);

        select  @instanceid_f                   = instanceid from iso_trans.t_module where id = @RecordId_f

        select  @LanguageId_f                   = isnull( @LanguageId_f, ( select languageid from iso_core.fn_inline_language(@SessionUserId_f)) );
        /*****************************************************************************************/
        --get guids used in event

        declare  @Pattern                       varchar(max)
                ,@NextPosit                     int   
                ,@EventString                   varchar(max) = N'';

        select  @EventString                    = concat(@EventString, ',' , e.script)
        from    iso_core.t_report e
        where   e.moduleid                      = (select moduleid from iso_trans.t_module where id = @RecordId_f);



        if object_id(N'tempdb..#GuidList') is null
                create table #GuidList   
                (
                        SourceId                uniqueidentifier
                );


        select   @Pattern       = '%[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]%'
                ,@EventString   = replace(@EventString,' - ','')
                ,@NextPosit     = patindex(@Pattern,@EventString)

        while @NextPosit > 0
        begin
                insert into #GuidList
                (
                        SourceId
                )
                select  cast(substring(@EventString,@NextPosit,36) as uniqueidentifier);

                select  @EventString    = stuff(@EventString,@NextPosit,36,'');

                select  @NextPosit      = patindex(@Pattern,@EventString)
        end;


        /*****************************************************************************************/
        --get source values

        if object_id(N'tempdb..#SourceItemTextReplace') is null
        begin
                create table #SourceItemTextReplace
                (
                                 id                             uniqueidentifier 
                                ,sq                             int identity(1,1)
                                ,sourceid                       uniqueidentifier 
                                ,sourceitemid                   uniqueidentifier 
                                ,anc_sourceitemid               uniqueidentifier 
                                ,languageid                     uniqueidentifier 
                                ,hierarchy                      hierarchyid      
                                ,display                        nvarchar(max)   collate database_default
                                ,display_full                   nvarchar(max)   collate database_default
                                ,factor                         nvarchar(max)   collate database_default
                                ,url                            nvarchar(2000)  collate database_default
                                ,isactive                       bit              
                                ,inactive_dueto_configchange    bit              
                                ,datalabel                      nvarchar(max)   collate database_default
                                ,display_full_id                nvarchar(max)   collate database_default
                                ,value_databinding              nvarchar(max)   collate database_default
                                ,rv                             rowversion       
                );
        
                create index ix__t_source_item_text_temp__sourceid_sourceitemid
                                on #SourceItemTextReplace(sourceid, sourceitemid);
        end;

        declare @TvpSourceItem                 iso_core.tt_source_item_data;

        insert into @TvpSourceItem
        (
                        sourceid
                ,sourceitemid
        )

        --Add sources from current module
        select   sp.sourceid
                ,dp.value_uniqueidentifier
        from    iso_trans.t_module m
        inner join
                iso_trans.v_module_data dp
        on      dp.recordid                     = m.id
        and     m.instanceid                    = @instanceid_f
        and     m.id                            = @RecordId_f
        inner join
                iso_core.t_module_definition sp
        on      dp.moduledefinitionid           = sp.id
        and     sp.sourceid                     is not null

        union

        --Add sources from sub-modules
        select   sc.sourceid
                ,dc.value_uniqueidentifier
        from    iso_trans.t_module m      
        inner join
                iso_trans.t_module_ancestor a
        on      m.id                            = a.recordid
        and     a.anc_instanceid                = @instanceid_f
        and     a.anc_recordid                  = @RecordId_f
        inner join
                iso_trans.v_module_data dc
        on      dc.recordid                     = a.recordid
        inner join
                iso_core.t_module_definition sc
        on      dc.moduledefinitionid           = sc.id
        and     sc.sourceid                     is not null

        union

        /*Add sources from event guids*/
        select   distinct s.id
                ,null
        from    #GuidList g      
        inner join
                iso_core.t_source s
        on      s.id                            = g.SourceId
        ; 

        exec  iso_core.LoadSourceItemText 
                 @SessionUserId                 = @SessionUserId_f
                ,@SessionId                     = @SessionId_f    
                ,@ProxyUserId                   = @ProxyUserId_f  
                ,@LanguageId                    = @LanguageId_f   
                ,@TvpSourceItem                 = @TvpSourceItem

        /*****************************************************************************************/
        declare		@sessionuserid									uniqueidentifier
			,@sessionid										uniqueidentifier
			,@proxyuserid									uniqueidentifier
			,@languageid									uniqueidentifier
			,@recordid										uniqueidentifier
			,@levelid										uniqueidentifier
			,@year											int

select		@sessionuserid                                 = ( select f.value from iso_core.fn_inline_xpath_uuid( x.d.value( N'@sessionuserid', N'nvarchar(max)' ) ) f )
			,@sessionid                                     = ( select f.value from iso_core.fn_inline_xpath_uuid( x.d.value( N'@sessionid', N'nvarchar(max)' ) ) f )
			,@proxyuserid                                   = ( select f.value from iso_core.fn_inline_xpath_uuid( x.d.value( N'@proxyuserid', N'nvarchar(max)' ) ) f )
			,@languageid                                   = ( select f.value from iso_core.fn_inline_xpath_uuid( x.d.value( N'@languageid', N'nvarchar(max)' ) ) f )
from		@xml.nodes( N'//iso' ) x(d);

select		@recordid                                 = ( select f.value from iso_core.fn_inline_xpath_uuid( x.d.value( N'@recordid', N'nvarchar(max)' ) ) f )
from		@xml.nodes( N'//iso/item' ) x(d);

declare @Users table (id uniqueidentifier, name nvarchar(max))
declare @Risk table (RecNo bigint, Riskdiscipline nvarchar(max))

insert into @Users
select u.id, d.name from iso_core.t_user u join iso_core.t_user_display d on u.id = d.userid where d.languageid = @languageid

;with Views as (
	select
	a.recordnumber as 'RecNo',t.name as 'Name'
FROM iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C a 
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a3 ON a.id = a3.recordid AND a3.moduledefinitionid = '61C03BE8-24FD-4378-9AAA-0DA65D03E82E' /* Impact type */
	LEFT JOIN iso_core.t_view_translation t on a3.value_uniqueidentifier = t.viewid and t.languageid = @languageid
where a.id = @recordid
)
insert into @Risk
select
	a.recordnumber as 'RecNo'
	,STUFF((SELECT ',' + v.Name
    FROM Views v
    WHERE v.RecNo = a.recordnumber
    FOR XML PATH('')), 1, 1, '') as 'Name'
	--,t.name
FROM iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C a
where a.id = @recordid
group by a.recordnumber

/* Audit */
;WITH LevelList
AS ( SELECT l.id, l.ancid, l.hierarchy_int, l.hierarchy.GetLevel() as 'level', l.hierarchy.ToString() as 'hier', l.hierarchy, t.name 
	FROM iso_core.t_level l join iso_core.t_level_translation t ON l.id = t.levelid 
	WHERE ancid IS NULL AND t.languageid = @languageid
	UNION ALL
	SELECT c.id, c.ancid, c.hierarchy_int, c.hierarchy.GetLevel() as 'level', c.hierarchy.ToString() as 'hier', c.hierarchy, t.name  
	FROM iso_core.t_level c join iso_core.t_level_translation t ON c.id = t.levelid 
	INNER JOIN LevelList ON c.ancid = LevelList.id
	WHERE c.ancid IS NOT NULL AND t.languageid = @languageid
),
AuditType AS
(
	SELECT
	'1_' + CAST(a.recordid as nvarchar(max)) as [AuditType_Link]
	,a.value_nvarchar as [AuditType_L1]  ,NULL as [AuditType_L2]  ,NULL as [AuditType_L3]  ,NULL as [AuditType_L4]  ,NULL as [AuditType_L5]  
	,CAST(a.value_nvarchar as nvarchar(max)) as [AuditType]
	FROM iso_trans.t_8A9F2915_4815_4C88_A970_7712E671BD70_data a --Level 1 Table Source 
	WHERE moduledefinitionid = 'C56E686E-2AB6-492D-B404-14ADD73C1183' --Level 1 moduledefinitionid
	--Level 2
	UNION ALL
	SELECT 
	'2_' + CAST(b.recordid as nvarchar(max)) as [AuditType_Link]
	,a.value_nvarchar as [AuditType_L1] 
	,b.value_nvarchar as [AuditType_L2]  ,NULL as [AuditType_L3]  ,NULL as [AuditType_L4]  ,NULL as [AuditType_L5] 
	,CAST(a.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(b.value_nvarchar as nvarchar(max)) as [AuditType]
	FROM iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_data b --Level 2 Table Source 
	JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_ancestor banc on b.recordid = banc.recordid
	JOIN iso_trans.t_8A9F2915_4815_4C88_A970_7712E671BD70_data a on banc.anc_recordid = a.recordid --Level 1 Table Source 
	WHERE b.moduledefinitionid = '0F53A4B9-55E6-4E34-ADF4-1A917BB097D1' --Level 2 moduledefinitionid
		and a.value_nvarchar IS NOT NULL 
	--Level 3
	UNION ALL	
	SELECT 
	'3_' + CAST(c.recordid as nvarchar(max)) as [AuditType_Link]
	,a.value_nvarchar as [AuditType_L1] 
	,b.value_nvarchar as [AuditType_L2] 
	,c.value_nvarchar as [AuditType_L3]  ,NULL as [AuditType_L4]  ,NULL as [AuditType_L5] 
	,CAST(a.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(b.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(c.value_nvarchar as nvarchar(max)) as [AuditType]
	FROM iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_data c --Level 3 Table Source 
	JOIN iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_ancestor canc on c.recordid = canc.recordid
	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_data b on canc.anc_recordid = b.recordid --Level 2 Table Source 
	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_ancestor banc on b.recordid = banc.recordid
	LEFT JOIN iso_trans.t_8A9F2915_4815_4C88_A970_7712E671BD70_data a on banc.anc_recordid = a.recordid --Level 1 Table Source 
	WHERE c.moduledefinitionid = '177643DE-3CC8-4564-9D96-1BD0E364B887' --Level 3 moduledefinitionid
		and b.value_nvarchar IS NOT NULL and a.value_nvarchar IS NOT NULL
	--Level 4
	UNION ALL	
	SELECT 
	'4_' + CAST(d.recordid as nvarchar(max)) as [AuditType_Link]
	,a.value_nvarchar as [AuditType_L1] 
	,b.value_nvarchar as [AuditType_L2] 
	,c.value_nvarchar as [AuditType_L3] 
	,d.value_nvarchar as [AuditType_L4]  ,NULL as [AuditType_L5] 
	,CAST(a.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(b.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(c.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(d.value_nvarchar as nvarchar(max)) as [AuditType]
	FROM iso_trans.t_4190B779_7B19_4682_9ADE_6C314BF3BEFD_data d --Level 4 Table Source 
	JOIN iso_trans.t_4190B779_7B19_4682_9ADE_6C314BF3BEFD_ancestor danc on d.recordid = danc.recordid
	LEFT JOIN iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_data c on danc.anc_recordid = c.recordid --Level 3 Table Source 
	LEFT JOIN iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_ancestor canc on c.recordid = canc.recordid
	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_data b on canc.anc_recordid = b.recordid --Level 2 Table Source 
	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_ancestor banc on b.recordid = banc.recordid
	LEFT JOIN iso_trans.t_8A9F2915_4815_4C88_A970_7712E671BD70_data a on banc.anc_recordid = a.recordid --Level 1 Table Source 
	WHERE d.moduledefinitionid = '61A676AF-4658-4548-B2B3-1C8BCD8681DE' --Level 4 moduledefinitionid
		and c.value_nvarchar IS NOT NULL and b.value_nvarchar IS NOT NULL and a.value_nvarchar IS NOT NULL
	--Level 5
	UNION ALL	
	SELECT 
	'5_' + CAST(e.recordid as nvarchar(max)) as [AuditType_Link]
	,a.value_nvarchar as [AuditType_L1] 
	,b.value_nvarchar as [AuditType_L2] 
	,c.value_nvarchar as [AuditType_L3] 
	,d.value_nvarchar as [AuditType_L4] 
	,e.value_nvarchar as [AuditType_L5] 
	,CAST(a.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(b.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(c.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(d.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(e.value_nvarchar as nvarchar(max)) as [AuditType]
	FROM iso_trans.t_99DA2901_7B92_48C3_8F2F_4985B18F6CA3_data e --Level 5 Table Source 
	JOIN iso_trans.t_99DA2901_7B92_48C3_8F2F_4985B18F6CA3_ancestor eanc on e.recordid = eanc.recordid
	LEFT JOIN iso_trans.t_4190B779_7B19_4682_9ADE_6C314BF3BEFD_data d on eanc.anc_recordid = d.recordid --Level 4 Table Source 
	LEFT JOIN iso_trans.t_4190B779_7B19_4682_9ADE_6C314BF3BEFD_ancestor danc on d.recordid = danc.recordid
	LEFT JOIN iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_data c on danc.anc_recordid = c.recordid --Level 3 Table Source 
	LEFT JOIN iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_ancestor canc on c.recordid = canc.recordid
	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_data b on canc.anc_recordid = b.recordid --Level 2 Table Source 
	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_ancestor banc on b.recordid = banc.recordid
	LEFT JOIN iso_trans.t_8A9F2915_4815_4C88_A970_7712E671BD70_data a on banc.anc_recordid = a.recordid --Level 1 Table Source 
	WHERE e.moduledefinitionid = '60FBC914-7786-4FA6-8FE6-1431A0D3F6DC' --Level 5 moduledefinitionid
		and d.value_nvarchar IS NOT NULL and c.value_nvarchar IS NOT NULL and b.value_nvarchar IS NOT NULL and a.value_nvarchar IS NOT NULL		
)
SELECT DISTINCT --a.id, 
	a.recordnumber as 'RecNo'
	,ll.name  as 'Businessunit' 
	, r1.Riskdiscipline
	--, at.AuditType as 'Audittype'
	, a19.value_nvarchar as 'Auditreference' 
	, u1.name as 'Responsibleperson'
	, CAST(a14.value_datetime as DATE) as 'Auditstartdate' 
	, CAST(a15.value_datetime as DATE) as 'Auditenddate' 
	, a9dd.display as 'Internal_externalaudit' 
	, a10dd.display as 'Status' 
	, a4.value_nvarchar as 'Introduction' 
	, a12.value_nvarchar as 'Auditobjective' 
	, a5.value_nvarchar as 'Summary' 
	, a3dd.display as 'Auditrating' 		
	, a8.value_nvarchar as 'Conclusion' 
FROM iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C a 
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a2 ON a.id = a2.recordid AND a2.moduledefinitionid = 'B1ED7656-E00D-4A2E-B3FF-93E068F7D531'	/* LevelList */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a3 ON a.id = a3.recordid AND a3.moduledefinitionid = '523C9133-C853-43A4-98DD-71FE64BB1BEF'	/* EHS - Audit Rating */
	LEFT JOIN iso_core.t_source_item_translation a3dd ON a3.value_uniqueidentifier = a3dd.sourceitemid AND a3dd.languageid = @languageid	/* DropDown for a3  */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a4 ON a.id = a4.recordid AND a4.moduledefinitionid = '9AAF2CD3-5F45-4560-962B-1E4A39280565'	/* textbox_nvarchar - Introduction */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a5 ON a.id = a5.recordid AND a5.moduledefinitionid = '9C956F79-A9C9-470F-975D-4923F2DB6E7A'	/* textbox_nvarchar - Summary */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a7 ON a.id = a7.recordid AND a7.moduledefinitionid = '61C03BE8-24FD-4378-9AAA-0DA65D03E82E'	/* ViewList */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a8 ON a.id = a8.recordid AND a8.moduledefinitionid = 'A57685F6-1561-4F09-8570-7FF89ED157F3'	/* textbox_nvarchar - Conclusion */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a9 ON a.id = a9.recordid AND a9.moduledefinitionid = '2C70ED4C-D256-4B45-B76F-7E916644A513'	/* Internal / External */
	LEFT JOIN iso_core.t_source_item_translation a9dd ON a9.value_uniqueidentifier = a9dd.sourceitemid AND a9dd.languageid = @languageid	/* DropDown for a9  */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a10 ON a.id = a10.recordid AND a10.moduledefinitionid = 'E8EBE770-3C9A-4EB6-93A4-35BF3D60C7EF'	/* EHS - Audit Status */
	LEFT JOIN iso_core.t_source_item_translation a10dd ON a10.value_uniqueidentifier = a10dd.sourceitemid AND a10dd.languageid = @languageid	/* DropDown for a10  */
	--LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a11 ON a.id = a11.recordid AND a11.moduledefinitionid = '0A030BBB-FB04-4676-9F2A-F08F6A6F7F58'	/* Core - Taxonomy */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a12 ON a.id = a12.recordid AND a12.moduledefinitionid = 'EE073962-0DB4-4FD6-B88F-95B13A10D358'	/* textbox_nvarchar - Audit objective */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a14 ON a.id = a14.recordid AND a14.moduledefinitionid = 'C58B4570-0BCC-4016-955F-BC39F5A7CBD9'	/* calendar - Audit start date */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a15 ON a.id = a15.recordid AND a15.moduledefinitionid = '155B5250-AFF6-4EE7-A2B2-200427F133C8'	/* calendar - Audit end date */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a17 ON a.id = a17.recordid AND a17.moduledefinitionid = 'DC3EE96D-3BB3-4B26-8D65-33EA527EFA79'	/* UserList */
	LEFT JOIN iso_trans.t_04D073E9_1951_4089_9C97_9FE4BD08D71C_data a19 ON a.id = a19.recordid AND a19.moduledefinitionid = 'ED2DE8C9-3BDE-4DD1-84BB-97D076DA5E4E'	/* textbox_nvarchar - Audit reference */	

	LEFT JOIN LevelList ll on a2.value_uniqueidentifier = ll.id
	LEFT JOIN @Risk r1 on a.recordnumber = r1.RecNo
	--LEFT JOIN AuditType at on CAST(a11.hierarchy_level as nvarchar(max)) + '_' + CAST(a11.value_uniqueidentifier as nvarchar(max)) = at.AuditType_Link
	LEFT JOIN @Users u1 on a17.value_uniqueidentifier = u1.id /* Responsible User */

WHERE a.id = @recordid

/* Audit Team */
;with Stakeholders as 
(
	SELECT recordid, value_nvarchar as 'Fullname' FROM iso_trans.t_DBB8904E_6939_4E34_841E_659DB6C1A25E_data where moduledefinitionid = '16CE7364-9A28-43D8-9EE9-D2609B77196D' --order by recordid
)
SELECT DISTINCT --a.id, 
	a.recordnumber as 'RecNo'
	, s1.Fullname as 'Fullname'
	, a2.value_nvarchar as 'Role' 
	, a3.value_nvarchar as 'Hours' 
	, CAST(a4.value_datetime as DATE) as 'Startdate' 
	, CAST(a5.value_datetime as DATE) as 'Enddate' 
FROM iso_trans.t_B0E96147_64DE_44E8_9A23_59CAF437F292 a 
	LEFT JOIN iso_trans.t_B0E96147_64DE_44E8_9A23_59CAF437F292_ancestor anc on a.id = anc.recordid /* Audit */
	LEFT JOIN iso_trans.t_B0E96147_64DE_44E8_9A23_59CAF437F292_data a1 ON a.id = a1.recordid AND a1.moduledefinitionid = '74F3ABB3-D328-4733-BFC4-9D151C8478D3'	/* Fullname*/
	
	LEFT JOIN iso_trans.t_B0E96147_64DE_44E8_9A23_59CAF437F292_data a2 ON a.id = a2.recordid AND a2.moduledefinitionid = '9D9BAC87-D7A1-4552-A9B0-08F2ACCC4157'	/* textbox_nvarchar - Role */
	LEFT JOIN iso_trans.t_B0E96147_64DE_44E8_9A23_59CAF437F292_data a3 ON a.id = a3.recordid AND a3.moduledefinitionid = 'CEE2D645-02D7-4931-9474-A2D4706B148B'	/* textbox_nvarchar - Hours */
	LEFT JOIN iso_trans.t_B0E96147_64DE_44E8_9A23_59CAF437F292_data a4 ON a.id = a4.recordid AND a4.moduledefinitionid = 'B1A6F86B-56C1-4100-81F6-F9DE01644413'	/* calendar - Start date */
	LEFT JOIN iso_trans.t_B0E96147_64DE_44E8_9A23_59CAF437F292_data a5 ON a.id = a5.recordid AND a5.moduledefinitionid = '0957E548-2540-4095-98A0-A8C30DB9FB72'	/* calendar - End date */
	LEFT JOIN Stakeholders s1 on a1.value_uniqueidentifier = s1.recordid
WHERE anc.anc_recordid = @recordid

/* Findings */
;WITH 
--AuditType AS
--(
--	SELECT
--	'1_' + CAST(a.recordid as nvarchar(max)) as [AuditType_Link]
--	,a.value_nvarchar as [AuditType_L1]  ,NULL as [AuditType_L2]  ,NULL as [AuditType_L3]  ,NULL as [AuditType_L4]  ,NULL as [AuditType_L5]  
--	,CAST(a.value_nvarchar as nvarchar(max)) as [AuditType]
--	FROM iso_trans.t_8A9F2915_4815_4C88_A970_7712E671BD70_data a --Level 1 Table Source 
--	WHERE moduledefinitionid = 'C56E686E-2AB6-492D-B404-14ADD73C1183' --Level 1 moduledefinitionid
--	--Level 2
--	UNION ALL
--	SELECT 
--	'2_' + CAST(b.recordid as nvarchar(max)) as [AuditType_Link]
--	,a.value_nvarchar as [AuditType_L1] 
--	,b.value_nvarchar as [AuditType_L2]  ,NULL as [AuditType_L3]  ,NULL as [AuditType_L4]  ,NULL as [AuditType_L5] 
--	,CAST(a.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(b.value_nvarchar as nvarchar(max)) as [AuditType]
--	FROM iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_data b --Level 2 Table Source 
--	JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_ancestor banc on b.recordid = banc.recordid
--	JOIN iso_trans.t_8A9F2915_4815_4C88_A970_7712E671BD70_data a on banc.anc_recordid = a.recordid --Level 1 Table Source 
--	WHERE b.moduledefinitionid = '0F53A4B9-55E6-4E34-ADF4-1A917BB097D1' --Level 2 moduledefinitionid
--		and a.value_nvarchar IS NOT NULL 
--	--Level 3
--	UNION ALL	
--	SELECT 
--	'3_' + CAST(c.recordid as nvarchar(max)) as [AuditType_Link]
--	,a.value_nvarchar as [AuditType_L1] 
--	,b.value_nvarchar as [AuditType_L2] 
--	,c.value_nvarchar as [AuditType_L3]  ,NULL as [AuditType_L4]  ,NULL as [AuditType_L5] 
--	,CAST(a.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(b.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(c.value_nvarchar as nvarchar(max)) as [AuditType]
--	FROM iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_data c --Level 3 Table Source 
--	JOIN iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_ancestor canc on c.recordid = canc.recordid
--	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_data b on canc.anc_recordid = b.recordid --Level 2 Table Source 
--	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_ancestor banc on b.recordid = banc.recordid
--	LEFT JOIN iso_trans.t_8A9F2915_4815_4C88_A970_7712E671BD70_data a on banc.anc_recordid = a.recordid --Level 1 Table Source 
--	WHERE c.moduledefinitionid = '177643DE-3CC8-4564-9D96-1BD0E364B887' --Level 3 moduledefinitionid
--		and b.value_nvarchar IS NOT NULL and a.value_nvarchar IS NOT NULL
--	--Level 4
--	UNION ALL	
--	SELECT 
--	'4_' + CAST(d.recordid as nvarchar(max)) as [AuditType_Link]
--	,a.value_nvarchar as [AuditType_L1] 
--	,b.value_nvarchar as [AuditType_L2] 
--	,c.value_nvarchar as [AuditType_L3] 
--	,d.value_nvarchar as [AuditType_L4]  ,NULL as [AuditType_L5] 
--	,CAST(a.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(b.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(c.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(d.value_nvarchar as nvarchar(max)) as [AuditType]
--	FROM iso_trans.t_4190B779_7B19_4682_9ADE_6C314BF3BEFD_data d --Level 4 Table Source 
--	JOIN iso_trans.t_4190B779_7B19_4682_9ADE_6C314BF3BEFD_ancestor danc on d.recordid = danc.recordid
--	LEFT JOIN iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_data c on danc.anc_recordid = c.recordid --Level 3 Table Source 
--	LEFT JOIN iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_ancestor canc on c.recordid = canc.recordid
--	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_data b on canc.anc_recordid = b.recordid --Level 2 Table Source 
--	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_ancestor banc on b.recordid = banc.recordid
--	LEFT JOIN iso_trans.t_8A9F2915_4815_4C88_A970_7712E671BD70_data a on banc.anc_recordid = a.recordid --Level 1 Table Source 
--	WHERE d.moduledefinitionid = '61A676AF-4658-4548-B2B3-1C8BCD8681DE' --Level 4 moduledefinitionid
--		and c.value_nvarchar IS NOT NULL and b.value_nvarchar IS NOT NULL and a.value_nvarchar IS NOT NULL
--	--Level 5
--	UNION ALL	
--	SELECT 
--	'5_' + CAST(e.recordid as nvarchar(max)) as [AuditType_Link]
--	,a.value_nvarchar as [AuditType_L1] 
--	,b.value_nvarchar as [AuditType_L2] 
--	,c.value_nvarchar as [AuditType_L3] 
--	,d.value_nvarchar as [AuditType_L4] 
--	,e.value_nvarchar as [AuditType_L5] 
--	,CAST(a.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(b.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(c.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(d.value_nvarchar as nvarchar(max)) + ' -> ' + CAST(e.value_nvarchar as nvarchar(max)) as [AuditType]
--	FROM iso_trans.t_99DA2901_7B92_48C3_8F2F_4985B18F6CA3_data e --Level 5 Table Source 
--	JOIN iso_trans.t_99DA2901_7B92_48C3_8F2F_4985B18F6CA3_ancestor eanc on e.recordid = eanc.recordid
--	LEFT JOIN iso_trans.t_4190B779_7B19_4682_9ADE_6C314BF3BEFD_data d on eanc.anc_recordid = d.recordid --Level 4 Table Source 
--	LEFT JOIN iso_trans.t_4190B779_7B19_4682_9ADE_6C314BF3BEFD_ancestor danc on d.recordid = danc.recordid
--	LEFT JOIN iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_data c on danc.anc_recordid = c.recordid --Level 3 Table Source 
--	LEFT JOIN iso_trans.t_8BC3781C_FEDF_415A_B8D2_84211D9033DE_ancestor canc on c.recordid = canc.recordid
--	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_data b on canc.anc_recordid = b.recordid --Level 2 Table Source 
--	LEFT JOIN iso_trans.t_C6EE3BF2_D3ED_4ABB_86A5_84E5621529CE_ancestor banc on b.recordid = banc.recordid
--	LEFT JOIN iso_trans.t_8A9F2915_4815_4C88_A970_7712E671BD70_data a on banc.anc_recordid = a.recordid --Level 1 Table Source 
--	WHERE e.moduledefinitionid = '60FBC914-7786-4FA6-8FE6-1431A0D3F6DC' --Level 5 moduledefinitionid
--		and d.value_nvarchar IS NOT NULL and c.value_nvarchar IS NOT NULL and b.value_nvarchar IS NOT NULL and a.value_nvarchar IS NOT NULL		
--),
Classification AS 
(
	SELECT a.id	,b.display FROM iso_core.t_source_item a LEFT JOIN iso_core.t_source_item_translation b ON a.id = b.sourceitemid 
	WHERE a.sourceid = '41EBEE39-7FA9-4887-8F59-49BCFD62D68D' AND b.languageid = @languageid
)
SELECT DISTINCT --a.id, 
	a.recordnumber as 'RecNo'
	, a2.value_nvarchar as 'Findingdescription' 
	, u1.name as 'Findingowner'
	, c1.display as 'Findingclassification'
	--,CAST(a1.hierarchy_level as nvarchar(max)) + '_' + CAST(a1.value_uniqueidentifier as nvarchar(max))
	, a1link.display as 'Auditelements'
	--, at.AuditType as 'Auditelements'
	, a7dd.display as 'Findingstatus' 
	
FROM iso_trans.t_92E56296_C110_4E25_9845_4252744B5786 a 
	LEFT JOIN iso_trans.t_92E56296_C110_4E25_9845_4252744B5786_ancestor anc on a.id = anc.recordid /* Audit */
	LEFT JOIN iso_trans.t_92E56296_C110_4E25_9845_4252744B5786_data a1 ON a.id = a1.recordid AND a1.moduledefinitionid = '600DFCFC-A1C4-4B9F-BF2F-3706414517E4' /* Core - Taxonomy */
	LEFT JOIN #SourceItemTextReplace a1link on a1.value_uniqueidentifier = a1link.sourceitemid AND a1link.sourceid = 'A8AA761F-094B-4449-965B-EA052D73BD13' and a1link.isactive = 1 
	LEFT JOIN iso_trans.t_92E56296_C110_4E25_9845_4252744B5786_data a2 ON a.id = a2.recordid AND a2.moduledefinitionid = '40ECC722-B08B-48F3-9906-3CFCE527C5CD'	/* textbox_nvarchar - Finding description */
	LEFT JOIN iso_trans.t_92E56296_C110_4E25_9845_4252744B5786_data a5 ON a.id = a5.recordid AND a5.moduledefinitionid = '434D9128-5EBC-4E25-9836-72A2C4451733'	/* UserList */
	LEFT JOIN iso_trans.t_92E56296_C110_4E25_9845_4252744B5786_data a6 ON a.id = a6.recordid AND a6.moduledefinitionid = '7689E71C-DC7E-41C1-9124-C6312596E956'	/* Finding classification */
	LEFT JOIN iso_trans.t_92E56296_C110_4E25_9845_4252744B5786_data a7 ON a.id = a7.recordid AND a7.moduledefinitionid = '763B9B77-A105-47D2-8AED-10F4D0E482DE'	/* Finding status */
	LEFT JOIN iso_core.t_source_item_translation a7dd ON a7.value_uniqueidentifier = a7dd.sourceitemid AND a7dd.languageid = @languageid	/* DropDown for a7  */
	--LEFT JOIN AuditType at on CAST(a1.hierarchy_level as nvarchar(max)) + '_' + CAST(a1.value_uniqueidentifier as nvarchar(max)) = at.AuditType_Link
	LEFT JOIN @Users u1 on a5.value_uniqueidentifier = u1.id /* Finding Owner */
	LEFT JOIN Classification c1 on a6.value_uniqueidentifier = c1.id
WHERE anc.anc_recordid = @recordid

/* Sign Off */
SELECT DISTINCT --a.id, 
	a.recordnumber as 'RecNo'
	, a1dd.display as 'Auditortype' 
	, u.name as 'Auditor' 
	--, a2dd.display as 'Auditor' 
	, CAST(a3.value_datetime as DATE) as 'Datesignedoff' 
	, a4.value_nvarchar as 'Comments' 
FROM iso_trans.t_7BDBD1F7_1BD4_4C8C_8182_8F5DAEC68823 a 
	LEFT JOIN iso_trans.t_7BDBD1F7_1BD4_4C8C_8182_8F5DAEC68823_ancestor anc on a.id = anc.recordid /* Audit */
	LEFT JOIN iso_trans.t_7BDBD1F7_1BD4_4C8C_8182_8F5DAEC68823_data a1 ON a.id = a1.recordid AND a1.moduledefinitionid = 'F8F35C1B-6B3C-4885-9834-C64C5DDA4555'	/* Audit - Auditor Type */
	LEFT JOIN iso_core.t_source_item_translation a1dd ON a1.value_uniqueidentifier = a1dd.sourceitemid AND a1dd.languageid = @languageid	/* DropDown for a1  */
	LEFT JOIN iso_trans.t_7BDBD1F7_1BD4_4C8C_8182_8F5DAEC68823_data a2 ON a.id = a2.recordid AND a2.moduledefinitionid = 'DEA38CFE-258E-4507-BE92-180D8536EF89'	/* UserList */
	LEFT JOIN iso_trans.t_7BDBD1F7_1BD4_4C8C_8182_8F5DAEC68823_data a3 ON a.id = a3.recordid AND a3.moduledefinitionid = 'F827E5FA-7D43-44C5-867C-2F9A5A283D0A'	/* Calendar - Date signed off */
	LEFT JOIN iso_trans.t_7BDBD1F7_1BD4_4C8C_8182_8F5DAEC68823_data a4 ON a.id = a4.recordid AND a4.moduledefinitionid = '5FC74CF8-0BE4-459D-9599-A35927F43D28'	/* textbox_nvarchar - Comments */
	LEFT JOIN @Users u on a2.value_uniqueidentifier = u.id
where anc.anc_recordid = @recordid

/* Actions */
SELECT DISTINCT --a.id, 
	a.recordnumber as 'RecNo'
	, a2.value_nvarchar as 'Actiondescription'
	, u1.name as 'Responsibleperson' 
	, CAST(a7.value_datetime as DATE) as 'Actionduedate' 
	, a9dd.display as 'Actionstatus' 
FROM iso_trans.t_EAA35FA1_8389_4D78_B97B_797D8BB9DAD0 a 
	LEFT JOIN iso_trans.t_EAA35FA1_8389_4D78_B97B_797D8BB9DAD0_ancestor anc on a.id = anc.recordid
	LEFT JOIN iso_trans.t_EAA35FA1_8389_4D78_B97B_797D8BB9DAD0_data a2 ON a.id = a2.recordid AND a2.moduledefinitionid = '1255F613-A69C-476A-8B05-4B87E5CA009F'	/* textbox_nvarchar - Action description */
	LEFT JOIN iso_trans.t_EAA35FA1_8389_4D78_B97B_797D8BB9DAD0_data a6 ON a.id = a6.recordid AND a6.moduledefinitionid = '7854D003-23E6-4A2E-AF2E-357C965FA684'	/* UserList */
	LEFT JOIN iso_core.t_source_item_translation a6dd ON a6.value_uniqueidentifier = a6dd.sourceitemid AND a6dd.languageid = @languageid	/* DropDown for a6  */
	LEFT JOIN iso_trans.t_EAA35FA1_8389_4D78_B97B_797D8BB9DAD0_data a7 ON a.id = a7.recordid AND a7.moduledefinitionid = 'A1A7A250-4916-472D-A6A5-CDA980F5DA52'	/* calendar - Action due date */
	LEFT JOIN iso_trans.t_EAA35FA1_8389_4D78_B97B_797D8BB9DAD0_data a9 ON a.id = a9.recordid AND a9.moduledefinitionid = 'FEEDA1FF-BDED-41F2-A970-81E75BE28850'	/* Action Status */
	LEFT JOIN iso_core.t_source_item_translation a9dd ON a9.value_uniqueidentifier = a9dd.sourceitemid AND a9dd.languageid = @languageid	/* DropDown for a9  */
	LEFT JOIN @Users u1 on a6.value_uniqueidentifier = u1.id
WHERE anc.anc_recordid = @recordid
	--AND anc.anc_instanceid = 'B6196CB4-4610-463D-9D54-7B18E614025F'
ORDER BY a.recordnumber

/*--------------------------------------------
*
*	RESULTSET DESCRIPTION - NB!!!! Required 
*
*	Labels each resultset designed in the RDLC
*	with the returned resultsets (0 based)
*
--------------------------------------------*/
select '0' as 'RecordSet', 'ds_Audit' as 'RecordSetName'
UNION ALL
select '1' as 'RecordSet', 'ds_Team' as 'RecordSetName'
UNION ALL
select '2' as 'RecordSet', 'ds_Findings' as 'RecordSetName'
UNION ALL
select '3' as 'RecordSet', 'ds_Signoff' as 'RecordSetName'
UNION ALL
select '4' as 'RecordSet', 'ds_Actions' as 'RecordSetName'