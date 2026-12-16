 If Object_Id(N'tempdb..#instancelist')									Is Not Null					Drop Table #instancelist;
 If Object_Id(N'tempdb..#modulelist')									Is Not Null					Drop Table #modulelist;
  If Object_Id(N'tempdb..#submoduleInstances')							Is Not Null					Drop Table #submoduleInstances;

create table #instancelist(InstanceId uniqueidentifier)
create table #modulelist(ModuleId uniqueidentifier)
create table #submoduleInstances(L2 uniqueidentifier,L3 uniqueidentifier,L4 uniqueidentifier,L5 uniqueidentifier,L6 uniqueidentifier,L7 uniqueidentifier)

insert into #instancelist
select '4A6263E6-17F6-406F-8349-E8B02921856A'

insert into #submoduleInstances
  select i2.id l2,i3.id l3,i4.id l4,i5.id l5,i6.id l6,i7.id l7
  from iso_core.t_module_instance i1
  left join iso_core.t_module_instance i2 on i1.id=i2.ancid
   left join iso_core.t_module_instance i3 on i2.id=i3.ancid
    left join iso_core.t_module_instance i4 on i3.id=i4.ancid
	 left join iso_core.t_module_instance i5 on i4.id=i5.ancid
	  left join iso_core.t_module_instance i6 on i5.id=i6.ancid
	  left join iso_core.t_module_instance i7 on i6.id=i7.ancid
  where i1.id in
(
	select InstanceId from #instancelist
)

insert into #instancelist
select distinct l2 from  #submoduleInstances

insert into #instancelist
select distinct l3 from  #submoduleInstances

insert into #instancelist
select distinct l4 from  #submoduleInstances

insert into #instancelist
select distinct l5 from  #submoduleInstances

insert into #instancelist
select distinct l6 from  #submoduleInstances

insert into #instancelist
select distinct l7 from  #submoduleInstances

insert into #modulelist
select moduleid from iso_core.t_module_instance
where id in
(
	select InstanceId from #instancelist
)

if object_id(N'tempdb..#Temp1') is not null                drop table #Temp1
create table #Temp1
	(
		moduledataid uniqueidentifier,
		field nvarchar(max),
		recordnumber float,
		tempid int identity(1,1)
	)

 insert into #Temp1(moduledataid,field,recordnumber)
  select e.id, e.value_nvarchar English,m.recordnumber from  iso_trans.t_module_data e
  left join iso_trans.t_module m on e.recordid=m.id  
  where  m.moduleid in (select moduleid from #modulelist)  
  and value_nvarchar is not null
  order by  e.value_nvarchar
  ;

  --select * from #Temp1
  --return

		DECLARE @min INT,
				@max INT,
				@moddataid uniqueidentifier,
				@eng nvarchar(500)='KSW08',
				@esp nvarchar(500)='KSW08'

		SET @min=(SELECT MIN(tempid) FROM #Temp1)
		SET @max=(SELECT Max(tempid) FROM #Temp1)

		

		WHILE @min<=@max
		BEGIN
				SET @moddataid=(SELECT moduledataid FROM #Temp1 WHERE tempid=@min)
				SET @eng=(SELECT field FROM #Temp1 WHERE tempid=@min)
				set @esp=(SELECT field FROM #Temp1 WHERE tempid=@min)

				print @min
		
		insert into iso_trans.t_module_data_translation
        (
            id
           ,moduledataid
           ,languageid
           ,value_nvarchar
        )
     select newid(),@moddataid,'A818B379-11B8-4553-A97A-45A64220118C',@esp
	 union
	 select newid(),@moddataid,'A50A7F35-56F8-451E-82D9-946BD9ADEDB4',@eng

	  insert into iso_trans.t_module_data_translation_audit
        (
            dt
           ,operationid
           ,sessionid
           ,audituserid
           ,proxyuserid
           ,id
           ,moduledataid
           ,languageid
           ,value_nvarchar
        )
	 select getdate(),'AF0A6A0E-1335-4E5C-A9E0-9321999FF9B8','4EB1159F-BB58-4033-BEB7-7924F6D6F7C3','12A94A82-076F-4816-B05F-F8E45A00775D',null,newid(),@moddataid,'A818B379-11B8-4553-A97A-45A64220118C',@esp
	 union
	 select getdate(),'AF0A6A0E-1335-4E5C-A9E0-9321999FF9B8','4EB1159F-BB58-4033-BEB7-7924F6D6F7C3','12A94A82-076F-4816-B05F-F8E45A00775D',null,newid(),@moddataid,'A50A7F35-56F8-451E-82D9-946BD9ADEDB4',@eng

	 
		SET @min=@min+1
        end