# Base image: Nginx web server on Alpine Linux (small size = faster pull, less disk)
FROM nginx:1.27-alpine

# Copy website files into the folder Nginx serves by default
COPY index.html style.css /usr/share/nginx/html/
COPY images/ /usr/share/nginx/html/images/

# Tell Docker the container listens on port 80 (documentation only)
EXPOSE 80

# No CMD needed: the Nginx base image already starts Nginx automatically
