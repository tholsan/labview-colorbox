<?xml version='1.0' encoding='UTF-8'?>
<Project Type="Project" LVVersion="20008000">
	<Property Name="CCSymbols" Type="Str"></Property>
	<Property Name="NI.LV.All.SaveVersion" Type="Str">20.0</Property>
	<Property Name="NI.LV.All.SourceOnly" Type="Bool">true</Property>
	<Property Name="NI.Project.Description" Type="Str"></Property>
	<Item Name="My Computer" Type="My Computer">
		<Property Name="server.app.propertiesEnabled" Type="Bool">true</Property>
		<Property Name="server.control.propertiesEnabled" Type="Bool">true</Property>
		<Property Name="server.tcp.enabled" Type="Bool">false</Property>
		<Property Name="server.tcp.port" Type="Int">0</Property>
		<Property Name="server.vi.callsEnabled" Type="Bool">true</Property>
		<Property Name="server.vi.propertiesEnabled" Type="Bool">true</Property>
		<Property Name="specify.custom.address" Type="Bool">false</Property>
		<Item Name="Examples" Type="Folder">
			<Item Name="Color Picker Example.vi" Type="VI" URL="../Examples/Color Picker Example.vi"/>
			<Item Name="Catch Colors Example.vi" Type="VI" URL="../Examples/Catch Colors Example.vi"/>
			<Item Name="Color Picker Simple Example.vi" Type="VI" URL="../Examples/Color Picker Simple Example.vi"/>
		</Item>
		<Item Name="Tests" Type="Folder">
			<Item Name="Color Picker Tests.lvlib" Type="Library" URL="../Tests/Color Picker Tests.lvlib"/>
		</Item>
		<Item Name="Color Picker.lvlib" Type="Library" URL="../Color Picker/Color Picker.lvlib"/>
		<Item Name="Dependencies" Type="Dependencies"/>
		<Item Name="Build Specifications" Type="Build"/>
	</Item>
</Project>
