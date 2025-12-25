## To be implemented on Azure.
Create  redis resource in Azure, to set up rate limiting properly.
For production, combine your Redis-backed limiter with an edge WAF/CDN and cloud DDoS protection for best results. look at ![alt text](../.github/instructions/startup-stack-architecture.png)
Use Azure Front Door with WAF on Azure.

Ensure this flow is achieved this weekend and write a blog about it and my bisect_ppx experience.

## env.example
Ensure the env example is setup on azure approprately but keep an eye on cost.
Azure services could be expensive.

## Todays task [ DONE ]
How can car owners request a ride, so a driver can come to the location of the user and drive(transport) them to the desired location.

Using the existing data model in this codebase, how would the flow look like, from the request. I want zero notification for now.
The user would have to call the driver with the driver registered phone number using the existing telecommunication channel by the user sim card in the user phone.
Most communication happens outside the app, this mvp phase.

Now I can create a ride request by the #ride_request.ml page Now I need to show this request to signed drivers so they may accept the request and the ride table will be updated with the selected driver_id.
