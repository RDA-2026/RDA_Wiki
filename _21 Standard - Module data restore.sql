
--167886
declare 
   @t_restore_instance_record iso_core.tt_module_data_restore_record
   ,@sessionuserid uniqueidentifier = N'B1F0CC77-9EDB-42F6-8396-215129902927'
   ,@sessionid uniqueidentifier = N'8F283ECF-346E-4D04-A102-25851946CBDD' -- N'EBCE784E-538F-4C32-8EDB-D8028317C13A'
   ,@instanceid uniqueidentifier = N'B6196CB4-4610-463D-9D54-7B18E614025F'
   ,@recordid uniqueidentifier = N'E25BBB75-94DE-4021-8CC5-DF24A608AA6F'
   ,@languageid uniqueidentifier = N'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'

insert  @t_restore_instance_record (instanceid,recordid)
select @instanceid, @recordid
union all
select distinct
	ma.instanceid 
	,ma.id
from iso_trans.t_module_ancestor_audit maa
left join iso_trans.t_module_audit ma 
on maa.recordid = ma.id 
inner join iso_trans.t_module_audit m
on maa.anc_recordid = m.id 
and m.instanceid = 'B6196CB4-4610-463D-9D54-7B18E614025F'
where m.recordnumber = 167886

--select * from @t_restore_instance_record
--return 

exec [iso_trans].[spe_module_data_restore]
   @tt_instanceid         = @t_restore_instance_record
   ,@input_sessionuserid   = @sessionuserid -- N'A0F23DB3-E96A-4E31-9C0A-B411663FCCA0'
   ,@input_sessionid       = @sessionid -- N'CA001ED8-C609-4235-A8BE-3FBD4B653FF5'
   ,@input_proxyuserid     = null
   ,@input_languageid      = @languageid