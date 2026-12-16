declare @t_restore_instance_record      iso_core.tt_module_data_restore_record

                insert  @t_restore_instance_record (instanceid,recordid)
                values  ('A38BD6B3-FAD6-47B5-8124-8F7DBEC01739','1a96ce8c-3043-4043-b9cb-3cc88840c845')

                exec [iso_trans].[spe_module_data_restore]
                         @tt_instanceid         = @t_restore_instance_record
                        ,@input_sessionuserid   = N'A0F23DB3-E96A-4E31-9C0A-B411663FCCA0'
                        ,@input_sessionid       = N'CA001ED8-C609-4235-A8BE-3FBD4B653FF5'
                        ,@input_proxyuserid     = null
                        ,@input_languageid      = N'A50A7F35-56F8-451E-82D9-946BD9ADEDB4'