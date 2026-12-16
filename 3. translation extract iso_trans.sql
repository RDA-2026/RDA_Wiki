If Object_Id(N'tempdb..#modulelist')									Is Not Null					Drop Table #modulelist;
create table #modulelist(ModuleId uniqueidentifier)
insert into #modulelist
select ''

select e.moduledataid, e.value_nvarchar English, d.value_nvarchar Spanish, tr.name, 'Moduledata translation' from  iso_trans.t_module_data_translation e
  left join  iso_trans.t_module_data_translation d on e.moduledataid=d.moduledataid and d.languageid='A818B379-11B8-4553-A97A-45A64220118C'   
  left join iso_trans.t_module_data dat on  e.moduledataid=dat.id
  left join iso_trans.t_module m on dat.recordid=m.id
  left join iso_core.t_module_translation tr on tr.moduleid=m.moduleid and tr.languageid='A818B379-11B8-4553-A97A-45A64220118C'  
  
  where 
  --e.languageid='A50A7F35-56F8-451E-82D9-946BD9ADEDB4'  
  
  
  --and 
  m.moduleid in (select ModuleId from #modulelist)
  --and e.value_nvarchar=d.value_nvarchar and try_convert(uniqueidentifier,d.value_nvarchar)is null 
  order by  e.value_nvarchar
  ;