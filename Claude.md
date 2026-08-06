This is a macOS app which can act as a configurable dashboard. Each item in the dashboard should be able to be configured with an implementation which knows how to extract the supported data.

If data is available then it should show that data - eg display the version and/or the health status.

We need to support multiple implementations - eg a version might be a plain text response containing the version or it might be a json response which we need a jsonpath for. We also want to support a spring boot implementation which uses actuator and has a response structure as defined here https://docs.spring.io/spring-boot/api/rest/actuator/health.html

So we need to make it extensible so we can add implementations easily and select the implementation to use when we add an application.

- layout: it should be configurable between the dense grid and compact table, easily switched
- grouping: Environment, Team or squad, Custom user-defined groups
- card_content: Overall health state (up/down/degraded), Version string
- impl_config: Pick implementation first, then the form adapts (Actuator needs no JSONPath)
- extensibility_ui: Yes — plus a way to define a custom one (name + JSONPath mappings) in-app
- mac_chrome: Menu bar (status item) popover, plus a main window
- states: Service down / unreachable
- refresh: Manual refresh only
- notifications: Notifications when a service goes down, Import/export config as JSON/YAML, Detail view per service (history, raw response)
