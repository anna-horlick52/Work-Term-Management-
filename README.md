# Work-Term-Management-
CP3520 Databases Term Project

## Description: 

This project has been created to develop a functional Work Term Management System that uses a functional HTML front end and a SQL database back end, connected with a PHP API. This will allow Students to monitor available co-op positions, submit applications, and monitor work term status in their program. It will allow employers to monitor submitted applications and post new positions based on semester. Co-op Coordinators can approve and review positions. 

## Instructions for Operation:

1.	Launch XAMPP Control Panel

  	 a.	Click the Start button next to Apache and MySQL, wait for the names to turn green
  	
2.	Create the Database
   
    a.	Use http://localhost/phpmyadmin
  
    b.	Import ProjectDML.sql and ProjectDDL.sql
  
    c.	Tables should appear in the left side
  
3.	Navigate back to the XAMPP Control Panel and click Explorer (right hand side)
   
    a.	Navigate to the folder location and open index.html and api.php
  	
         i.	Submitted in coop zip folder
  	 
    b.	Default credentials used:
  	 
         i.	Username: root
  	
         ii.	Password: null, field empty
  	
4.	In the XAMPP Control Panel and select Admin on the Apache row
   
    a.	Add api.php?action=positions to the end of the address in the browser.
  	
         i.	This will show all available positions in a JSON format, testing that the api is functional

        ii.	Positions can be substituted with any other table
  	
5.	When Admin is selected, it opens the XAMPP start page. In the address bar of the browser, delete everything after localhost/
   
    a.	Enter coop/index.html

        i.	localhost/coop/index.html is the final browser address. This should open the Coop Management Application, where data from the tables created will be   available for use. 

