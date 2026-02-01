## To be implemented on Azure.
Create  redis resource in Azure, to set up rate limiting properly.
For production, combine your Redis-backed limiter with an edge WAF/CDN and cloud DDoS protection for best results. look at ![alt text](../.github/instructions/startup-stack-architecture.png)
Use Azure Front Door with WAF on Azure.

Ensure this flow is achieved this weekend and write a blog about it and my bisect_ppx experience.

## env.example
Ensure the env example is setup on azure approprately but keep an eye on cost.
Azure services could be expensive.

## Todays task [ Not Started ]

> Do a db table upgrade where the ride table in #ride.ml has the driver_number and the car-owner_number so I will stop doing left-joins with the user table or driver table. After adding the records across all the mappers, repository, services and handler, ensure to do a databse migration.

> Do car-owner dashboard, so they may see when a driver has accepted their ride request, showing the drivers phone number too, and mark a trip as completed then display price for the trip.

> A driver can not accept more than one ride at at time. 
Once a ride is completed, they may then begin to accept pending rides.

> Do a payment table design for completed rides so that car-owner may pay driver.

### Create a staging-db-redesign-trunk branch then a db-redesign branch 

> The former will always have the latest staging pull and commits then the latter, is where I will work on the db design and ensure no merge conflicts.

> Database migrations
user (id primary key, fname, lname, phone_num, email, passwd)
car_owner (id references user(id), vehicle_desc)
driver (id references user(id), years_of_xp, license_number, location)

Then I will, 
1] Eliminate all Dream.json object render in my application upon an Error path.


This is mega.
