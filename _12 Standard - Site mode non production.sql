declare @checksum int
set @checksum = 1
 
exec dbo.settings 'Production checksum', @checksum  


